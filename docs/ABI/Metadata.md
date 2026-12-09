# Swift Runtime Metadata

This document describes the metadata records the Swift compiler emits into
binaries and the Swift runtime reads: what produces each record, what consumes
it and why, and its exact byte layout. Every reference from one record to
another is a link, so a chain of pointers can be followed through the document.

It currently covers protocols and protocol conformances:

- [Protocol records](#protocol-record) and
  [protocol descriptors](#protocol-descriptor), with their
  [protocol requirements](#protocol-requirement).
- [Protocol conformance records](#protocol-conformance-record) and
  [protocol conformance descriptors](#protocol-conformance-descriptor), with
  their [resilient witnesses](#resilient-witness),
  [generic witness table](#generic-witness-table) and
  [global actor reference](#global-actor-reference).
- The [witness tables](#witness-table) a conformance produces.
- [Generic requirement descriptors](#generic-requirement-descriptor), which
  both protocols and conformances use.

The C++ definitions in [`include/swift/ABI/`](../../include/swift/ABI/) are the
source of truth. Each section names the definition it describes.

## Contents

- [Overview](#overview)
- [Conventions](#conventions)
  - [Relative pointers](#relative-pointers)
  - [Compact function pointers](#compact-function-pointer)
  - [Mangled names](#mangled-names)
  - [Pointer authentication](#pointer-authentication)
  - [Sections](#sections)
- [Context descriptor header](#context-descriptor)
- [Protocol record](#protocol-record)
- [Protocol descriptor](#protocol-descriptor)
  - [Protocol requirement](#protocol-requirement)
  - [Requirement descriptor symbols](#requirement-descriptor-symbols)
- [Protocol conformance record](#protocol-conformance-record)
- [Protocol conformance descriptor](#protocol-conformance-descriptor)
  - [Type reference](#type-reference)
  - [Resilient witness](#resilient-witness)
  - [Generic witness table](#generic-witness-table)
  - [Global actor reference](#global-actor-reference)
- [Witness table](#witness-table)
- [Generic requirement descriptor](#generic-requirement-descriptor)
  - [Generic pack shape descriptor](#generic-pack-shape-descriptor)
- [Runtime operations](#runtime-operations)
- [Worked example](#worked-example)

<a id="overview"></a>
## Overview

A protocol conformance `S: P` is described by a
[protocol conformance descriptor](#protocol-conformance-descriptor), which
points at the [protocol descriptor](#protocol-descriptor) for `P`, at the
nominal type descriptor for `S`, and at a [witness table](#witness-table) or
witness table pattern. The runtime finds conformance descriptors through
[conformance records](#protocol-conformance-record) in a dedicated section of
each image, and finds protocol descriptors by name through
[protocol records](#protocol-record).

```mermaid
graph LR
  PR["protocol record<br/>__swift5_protos"] --> PD["protocol descriptor<br/>$s…Mp"]
  CR["conformance record<br/>__swift5_proto"] --> CD["conformance descriptor<br/>$s…Mc"]
  CD -- Protocol --> PD
  CD -- TypeRef --> TD["type context descriptor<br/>$s…Mn"]
  CD -- WitnessTablePattern --> WT["witness table<br/>$s…WP / $s…Wp"]
  WT -- "word 0" --> CD
  CD -- "resilient witness" --> RQ["protocol requirement<br/>$s…Tq / Tl / Tn / Tb"]
  RQ -. "lives inside" .-> PD
  PD -- Parent --> MD["module descriptor<br/>$s…MXM"]
```

```
+---------------------+------------------------+------------------------+------------------------+
| Record              | Emitted by             | Read by                | Used for               |
+---------------------+------------------------+------------------------+------------------------+
| Protocol record     | Compiler               | Runtime                | Finding a protocol     |
|                     |                        |                        | descriptor from a      |
|                     |                        |                        | mangled name.          |
+---------------------+------------------------+------------------------+------------------------+
| Protocol descriptor | Compiler               | Runtime, remote        | Identifying a          |
|                     |                        | inspection             | protocol; laying out   |
|                     |                        |                        | and filling in its     |
|                     |                        |                        | witness tables.        |
+---------------------+------------------------+------------------------+------------------------+
| Conformance record  | Compiler               | Runtime, dyld, remote  | Enumerating every      |
|                     |                        | inspection             | conformance in an      |
|                     |                        |                        | image.                 |
+---------------------+------------------------+------------------------+------------------------+
| Conformance         | Compiler               | Runtime, dyld, remote  | Answering "does type T |
| descriptor          |                        | inspection             | conform to P", and     |
|                     |                        |                        | producing the witness  |
|                     |                        |                        | table.                 |
+---------------------+------------------------+------------------------+------------------------+
| Witness table       | Compiler (static),     | Compiled code, runtime | Dispatching protocol   |
|                     | runtime (instantiated) |                        | requirements.          |
+---------------------+------------------------+------------------------+------------------------+
```

The runtime never emits protocol or conformance descriptors. It builds
[witness tables](#witness-table) from them, and caches lookup results in its
own data structures, which are not ABI.

<a id="conventions"></a>
## Conventions

All multi-byte fields are in target byte order. Descriptors are 4-byte
aligned. Unless stated otherwise, a field is 32 bits wide regardless of the
target's pointer size, because most references are
[relative pointers](#relative-pointers). Offsets in layout tables are in bytes
from the start of the record.

Records with a variable-length tail use "trailing objects": optional or
counted arrays laid out back to back after the fixed header, in a fixed order.
Each layout table lists them in that order along with the condition that
controls each one's presence or count. Records are emitted packed, so a
trailing object starts immediately after the previous one.

<a id="relative-pointers"></a>
### Relative pointers

Defined in [`include/swift/Basic/RelativePointer.h`](../../include/swift/Basic/RelativePointer.h).

A relative pointer is a signed 32-bit offset from the address of the pointer
field itself to its target. Relative pointers need no load-time relocation, so
the records that contain them can live in read-only, shareable memory.

<a id="relative-direct-pointer"></a>
**Direct.** `target = &field + offset`. In a nullable direct pointer, an
offset of 0 means null. Fields of this kind are written `RelDirect<T>` below.

<a id="relative-indirectable-pointer"></a>
**Indirectable.** The low bit selects between a direct and an indirect
reference:

```
raw      = *(int32_t *)&field
address  = &field + (raw & ~1)
target   = (raw & 1) ? *(T **)address : (T *)address
```

An indirect reference points at a pointer-sized slot (a GOT entry) holding the
target's absolute address. The compiler uses one when the target may be
defined in another image. Targets must be at least 2-byte aligned. A raw value
of 0 is null when the field is nullable. Fields of this kind are written
`RelIndirectable<T>` below.

<a id="relative-int-pair"></a>
**Indirectable with integer.** Some fields store a small integer in the low
bits that alignment leaves free, above the indirect bit. Bit 0 is the indirect
flag and the integer occupies the bits above it, up to the target's alignment.
The integer bits are masked off before the offset is applied. Fields of this
kind are written `RelIndirectableIntPair<T, Int>` below.

<a id="compact-function-pointer"></a>
### Compact function pointers

Defined in [`include/swift/ABI/CompactFunctionPointer.h`](../../include/swift/ABI/CompactFunctionPointer.h)
and [`include/swift/ABI/TargetLayout.h`](../../include/swift/ABI/TargetLayout.h).

A 32-bit reference to a function. On most targets it is a
[direct relative pointer](#relative-direct-pointer). On WebAssembly, where
data cannot refer to code by relative offset, it is an absolute 32-bit
function pointer instead (`AbsoluteFunctionPointer`); the compiler selects this
with `IRGenOptions::CompactAbsoluteFunctionPointer` and the runtime with
`SWIFT_COMPACT_ABSOLUTE_FUNCTION_POINTER`. Fields of this kind are written
`CompactFn` below.

<a id="mangled-names"></a>
### Mangled names

Several fields point to a mangled type name rather than to metadata. These are
NUL-terminated mangled strings without the `$s` prefix, which may embed
symbolic references: a control byte in the range `0x01`–`0x17` followed by a
4-byte relative offset to a context descriptor or other record, or a byte in
`0x18`–`0x1F` followed by a pointer-sized absolute reference. See
"Symbolic references" in [Mangling.rst](Mangling.rst). The runtime turns these
into metadata with `swift_getTypeByMangledName`.

<a id="pointer-authentication"></a>
### Pointer authentication

On arm64e, pointers stored in metadata are signed. The discriminators are in
`SpecialPointerAuthDiscriminators` in
[`include/swift/ABI/MetadataValues.h`](../../include/swift/ABI/MetadataValues.h),
the compiler's schemas in `setPointerAuthOptions` in
[`lib/IRGen/IRGen.cpp`](../../lib/IRGen/IRGen.cpp), and the runtime's
qualifiers in [`include/swift/Runtime/Config.h`](../../include/swift/Runtime/Config.h).
The ones that affect the records in this document:

```
+--------------------------------+----------------------------+-------------------------------+
| What                           | Key                        | Discriminator                 |
+--------------------------------+----------------------------+-------------------------------+
| GOT slot behind an indirect    | DA                         | address blended with          |
| reference to a context         |                            | TypeDescriptor = 0xae86       |
| descriptor (including protocol |                            |                               |
| descriptors)                   |                            |                               |
+--------------------------------+----------------------------+-------------------------------+
| Witness table word 0 (the      | DA                         | address blended with          |
| conformance descriptor)        |                            | ProtocolConformanceDescriptor |
|                                |                            | = 0xc6eb                      |
+--------------------------------+----------------------------+-------------------------------+
| Method witnesses in a witness  | IA (DA for async and       | address blended with the      |
| table                          | callee-allocated coroutine | requirement's extra           |
|                                | witnesses, which are data) | discriminator                 |
+--------------------------------+----------------------------+-------------------------------+
| Associated type and associated | IA                         | address blended with the      |
| conformance witnesses          |                            | requirement's extra           |
|                                |                            | discriminator                 |
+--------------------------------+----------------------------+-------------------------------+
| Base protocol witnesses        | unsigned                   | —                             |
+--------------------------------+----------------------------+-------------------------------+
```

Relative pointers themselves are never signed. Only absolute pointers are:
GOT slots and the words of a witness table.

<a id="sections"></a>
### Sections

```
+---------------------+------------------------+------------------------------+------------+
| Records             | Mach-O                 | ELF and Wasm                 | COFF       |
+---------------------+------------------------+------------------------------+------------+
| Protocol records    | __TEXT,__swift5_protos | swift5_protocols             | .sw5prt$B  |
| Conformance records | __TEXT,__swift5_proto  | swift5_protocol_conformances | .sw5prtc$B |
+---------------------+------------------------+------------------------------+------------+
```

The compiler emits the section names in `IRGenModule::emitSwiftProtocols` and
`IRGenModule::emitProtocolConformances` in
[`lib/IRGen/GenDecl.cpp`](../../lib/IRGen/GenDecl.cpp). The runtime locates
them per image: on Darwin through dyld in
[`ImageInspectionMachO.cpp`](../../stdlib/public/runtime/ImageInspectionMachO.cpp),
on ELF and Wasm through the section bounds that
[`SwiftRT-ELF.cpp`](../../stdlib/public/runtime/SwiftRT-ELF.cpp) and
[`SwiftRT-WASM.cpp`](../../stdlib/public/runtime/SwiftRT-WASM.cpp) record, and
on COFF by bracketing the `$B` section with `$A` and `$C` sections in
[`SwiftRT-COFF.cpp`](../../stdlib/public/runtime/SwiftRT-COFF.cpp). Code
compiled for a JIT passes both arrays to `swift_registerProtocols` and
`swift_registerProtocolConformances` instead.

The descriptors themselves are ordinary constant data. On Mach-O, protocol
descriptors go in `__TEXT,__constg_swiftt` alongside type descriptors, and
conformance descriptors in `__TEXT,__const`.

<a id="context-descriptor"></a>
## Context descriptor header

Defined as `TargetContextDescriptor` in
[`include/swift/ABI/Metadata.h`](../../include/swift/ABI/Metadata.h), flags in
[`MetadataValues.h`](../../include/swift/ABI/MetadataValues.h).

Every context descriptor — module, extension, anonymous context, protocol,
opaque type, class, struct, enum — starts with this 8-byte header. A
[protocol descriptor](#protocol-descriptor) is one kind of context descriptor.

```
+--------+------+--------+------------------------------------+------------------------------------+
| Offset | Size | Field  | Encoding                           | Meaning                            |
+--------+------+--------+------------------------------------+------------------------------------+
| 0      | 4    | Flags  | ContextDescriptorFlags             | Kind and common flags.             |
+--------+------+--------+------------------------------------+------------------------------------+
| 4      | 4    | Parent | RelIndirectable<ContextDescriptor> | The enclosing context. Following   |
|        |      |        | , nullable                         | Parent repeatedly always reaches a |
|        |      |        |                                    | module descriptor, whose Parent is |
|        |      |        |                                    | null.                              |
+--------+------+--------+------------------------------------+------------------------------------+
```

<a id="context-descriptor-flags"></a>
### `ContextDescriptorFlags`

```
+-------+---------------------------------------------------------------------------------------+
| Bits  | Meaning                                                                               |
+-------+---------------------------------------------------------------------------------------+
| 0–4   | Kind.                                                                                 |
+-------+---------------------------------------------------------------------------------------+
| 5     | Has invertible protocols: a trailing InvertibleProtocolSet records which of Copyable, |
|       | Escapable, etc. the context suppresses.                                               |
+-------+---------------------------------------------------------------------------------------+
| 6     | Unique: this is the one descriptor for the context, so descriptors can be compared by |
|       | address.                                                                              |
+-------+---------------------------------------------------------------------------------------+
| 7     | Generic: the descriptor has a generic context in its trailing objects.                |
+-------+---------------------------------------------------------------------------------------+
| 8–15  | Reserved.                                                                             |
+-------+---------------------------------------------------------------------------------------+
| 16–31 | Kind-specific flags. For a protocol, ProtocolContextDescriptorFlags.                  |
+-------+---------------------------------------------------------------------------------------+
```

<a id="context-descriptor-kind"></a>
### `ContextDescriptorKind`

```
+-------+---------------------------+
| Value | Kind                      |
+-------+---------------------------+
| 0     | Module                    |
| 1     | Extension                 |
| 2     | Anonymous                 |
| 3     | Protocol                  |
| 4     | Opaque type               |
| 16    | Class                     |
| 17    | Struct                    |
| 18    | Enum                      |
| 19–31 | Reserved for other types. |
+-------+---------------------------+
```

<a id="protocol-record"></a>
## Protocol record

Defined as `TargetProtocolRecord` in
[`include/swift/ABI/Metadata.h`](../../include/swift/ABI/Metadata.h).
Symbol: `$s<protocol>Hr` (private).

- **Emitted by:** the compiler, one per Swift protocol defined in the module
  (`IRGenModule::emitSwiftProtocols`). Marker protocols and `@objc` protocols
  have none.
- **Read by:** the runtime (`_searchProtocolRecords` in
  [`MetadataLookup.cpp`](../../stdlib/public/runtime/MetadataLookup.cpp)).
- **Used for:** resolving a protocol named in a mangled name, when the name
  isn't a symbolic reference to the descriptor or a standard-library
  abbreviation. The runtime scans all registered protocol records, compares
  each descriptor against the name, and caches the result by name.

An array of these records forms the [protocol records section](#sections).

```
+--------+------+----------+-----------------------------------+-------------------------------+
| Offset | Size | Field    | Encoding                          | Meaning                       |
+--------+------+----------+-----------------------------------+-------------------------------+
| 0      | 4    | Protocol | RelIndirectableIntPair<ProtocolDe | The protocol. The integer bit |
|        |      |          | scriptor, bool>                   | (bit 1) is reserved and zero. |
+--------+------+----------+-----------------------------------+-------------------------------+
```

<a id="protocol-descriptor"></a>
## Protocol descriptor

Defined as `TargetProtocolDescriptor` in
[`include/swift/ABI/Metadata.h`](../../include/swift/ABI/Metadata.h). The fixed
header is mirrored as `_SwiftProtocolDescriptorHeader` in
[`stdlib/public/SwiftShims/swift/shims/Metadata.h`](../../stdlib/public/SwiftShims/swift/shims/Metadata.h).
Symbol: `$s<protocol>Mp`.

- **Emitted by:** the compiler, in the module that defines the protocol
  (`ProtocolDescriptorBuilder` in
  [`lib/IRGen/GenMeta.cpp`](../../lib/IRGen/GenMeta.cpp), from
  `IRGenModule::emitProtocolDecl`). Marker protocols have no descriptor.
  `@objc` protocols use the Objective-C `protocol_t` layout instead.
- **Read by:** the runtime, and remote inspection
  ([`MetadataReader.h`](../../include/swift/Remote/MetadataReader.h),
  [`TypeRefBuilder.h`](../../include/swift/RemoteInspection/TypeRefBuilder.h)),
  which reads names and requirements out of a binary or another process.
- **Used for:**
  - Identity. A protocol descriptor is unique, so the runtime compares
    protocols by descriptor address: in conformance lookup, in existential
    type metadata, and in [generic requirements](#generic-requirement-descriptor).
  - Witness table layout. Requirement *i* is witnessed by word *i* + 1 of a
    [witness table](#witness-table). The runtime uses the requirement array to
    place [resilient witnesses](#resilient-witness), fill in defaults, and
    sign each witness correctly.
  - Associated types. The runtime maps an associated type name to its
    requirement through `AssociatedTypeNames`, and
    `swift_getAssociatedTypeWitness` receives requirement addresses directly.
  - Existential representation. The class constraint and special-protocol
    flags determine how an existential of the protocol is laid out
    (`swift_getExistentialTypeMetadata` in
    [`Metadata.cpp`](../../stdlib/public/runtime/Metadata.cpp)).

```
+--------+--------+--------------------------+--------------------------+--------------------------+
| Offset | Size   | Field                    | Encoding                 | Meaning                  |
+--------+--------+--------------------------+--------------------------+--------------------------+
| 0      | 4      | Flags                    | ContextDescriptorFlags   | Kind 3 (protocol),       |
|        |        |                          |                          | unique. Bits 16–31 are P |
|        |        |                          |                          | rotocolContextDescriptor |
|        |        |                          |                          | Flags. Never generic.    |
+--------+--------+--------------------------+--------------------------+--------------------------+
| 4      | 4      | Parent                   | RelIndirectable<ContextD | The enclosing context:   |
|        |        |                          | escriptor>               | the module descriptor,   |
|        |        |                          |                          | or the type descriptor   |
|        |        |                          |                          | for a protocol nested in |
|        |        |                          |                          | a type.                  |
+--------+--------+--------------------------+--------------------------+--------------------------+
| 8      | 4      | Name                     | RelDirect<char>          | The unqualified name,    |
|        |        |                          |                          | NUL-terminated.          |
+--------+--------+--------------------------+--------------------------+--------------------------+
| 12     | 4      | NumRequirementsInSignatu | uint32_t                 | Count of the requirement |
|        |        | re                       |                          | signature array below.   |
+--------+--------+--------------------------+--------------------------+--------------------------+
| 16     | 4      | NumRequirements          | uint32_t                 | Count of the             |
|        |        |                          |                          | requirements array       |
|        |        |                          |                          | below; also the number   |
|        |        |                          |                          | of witnesses in a        |
|        |        |                          |                          | witness table, not       |
|        |        |                          |                          | counting word 0.         |
+--------+--------+--------------------------+--------------------------+--------------------------+
| 20     | 4      | AssociatedTypeNames      | RelDirect<char>,         | Space-separated          |
|        |        |                          | nullable                 | associated type names,   |
|        |        |                          |                          | in the order of their As |
|        |        |                          |                          | sociatedTypeAccessFuncti |
|        |        |                          |                          | on requirements. Null if |
|        |        |                          |                          | the protocol has none.   |
|        |        |                          |                          | Names that require       |
|        |        |                          |                          | escaping use the         |
|        |        |                          |                          | runtime's raw-identifier |
|        |        |                          |                          | form.                    |
+--------+--------+--------------------------+--------------------------+--------------------------+
| 24     | 16     | COMInterfaceID           | uint8_t[16]              | Present only if the      |
|        |        |                          |                          | special protocol is COM. |
|        |        |                          |                          | The interface's GUID.    |
+--------+--------+--------------------------+--------------------------+--------------------------+
|        | 12 × n | requirement signature    | GenericRequirementDescri | The protocol's           |
|        |        |                          | ptor[NumRequirementsInSi | requirement signature,   |
|        |        |                          | gnature]                 | written in terms of Self |
|        |        |                          |                          | (mangled x): inherited   |
|        |        |                          |                          | protocols, constraints   |
|        |        |                          |                          | on associated types, and |
|        |        |                          |                          | inverses.                |
+--------+--------+--------------------------+--------------------------+--------------------------+
|        | 8 × m  | requirements             | ProtocolRequirement[NumR | One per witness table    |
|        |        |                          | equirements]             | entry, in witness table  |
|        |        |                          |                          | order.                   |
+--------+--------+--------------------------+--------------------------+--------------------------+
```

The runtime doesn't read the requirement signature's contents; it only skips
over it to reach the requirements.

<a id="protocol-context-descriptor-flags"></a>
### `ProtocolContextDescriptorFlags`

Bits 16–31 of the descriptor's `Flags`. Bit numbers below are within that
16-bit field.

```
+------+---------------------+--------------------------------------------------------------------+
| Bits | Field               | Meaning                                                            |
+------+---------------------+--------------------------------------------------------------------+
| 0    | HasClassConstraint  | A ProtocolClassConstraint. 0 means the protocol is                 |
|      |                     | class-constrained; 1 means it isn't.                               |
+------+---------------------+--------------------------------------------------------------------+
| 1    | IsResilient         | The protocol is resilient: it was compiled with library evolution, |
|      |                     | and its requirements may carry default implementations.            |
|      |                     | Conformances from other modules use resilient witnesses.           |
+------+---------------------+--------------------------------------------------------------------+
| 2–7  | SpecialProtocolKind | A SpecialProtocol.                                                 |
+------+---------------------+--------------------------------------------------------------------+
| 8–15 | —                   | Reserved.                                                          |
+------+---------------------+--------------------------------------------------------------------+
```

<a id="protocol-class-constraint"></a>
`ProtocolClassConstraint`: `Class` = 0, `Any` = 1. The inverted sense keeps
the zero value compatible with Objective-C `protocol_t`.

<a id="special-protocol"></a>
`SpecialProtocol`:

```
+-------+---------------+---------------------------------------------------------------------+
| Value | Protocol      | Effect                                                              |
+-------+---------------+---------------------------------------------------------------------+
| 0     | None          |                                                                     |
+-------+---------------+---------------------------------------------------------------------+
| 1     | Error         | Existentials of the protocol use the boxed error representation.    |
+-------+---------------+---------------------------------------------------------------------+
| 2     | COM interface | The descriptor carries COMInterfaceID, and existentials use the COM |
|       |               | representation.                                                     |
+-------+---------------+---------------------------------------------------------------------+
```

<a id="protocol-requirement"></a>
### Protocol requirement

Defined as `TargetProtocolRequirement` in
[`include/swift/ABI/Metadata.h`](../../include/swift/ABI/Metadata.h).

One entry in a [protocol descriptor](#protocol-descriptor)'s requirement
array. Its index determines its witness table slot: requirement *i* is
witnessed by word *i* + 1. Its address identifies the requirement, and other
records refer to it by address through the
[requirement descriptor symbols](#requirement-descriptor-symbols).

```
+--------+------+-----------------------+---------------------------+-----------------------------+
| Offset | Size | Field                 | Encoding                  | Meaning                     |
+--------+------+-----------------------+---------------------------+-----------------------------+
| 0      | 4    | Flags                 | ProtocolRequirementFlags  | Kind and signing            |
|        |      |                       |                           | information.                |
+--------+------+-----------------------+---------------------------+-----------------------------+
| 4      | 4    | DefaultImplementation | CompactFn or              | The default witness, used   |
|        |      |                       | RelDirect<void>, nullable | when a conformance supplies |
|        |      |                       |                           | none. Only resilient        |
|        |      |                       |                           | protocols have defaults.    |
|        |      |                       |                           | See below for the encoding. |
+--------+------+-----------------------+---------------------------+-----------------------------+
```

The encoding of `DefaultImplementation` depends on the kind
(`ProtocolRequirementFlags::isFunctionImpl`):

```
+----------------------------------------+-----------+-------------------------------------------+
| Kind                                   | Encoding  | Target                                    |
+----------------------------------------+-----------+-------------------------------------------+
| Synchronous Method, Init, Getter,      | CompactFn | The default implementation.               |
| Setter, ReadCoroutine, ModifyCoroutine |           |                                           |
+----------------------------------------+-----------+-------------------------------------------+
| Async method, or callee-allocated      | RelDirect | The async or coroutine function pointer   |
| coroutine                              |           | record.                                   |
+----------------------------------------+-----------+-------------------------------------------+
| AssociatedTypeAccessFunction           | RelDirect | A mangled name for the default type, plus |
|                                        |           | 1. The odd address marks it as a mangled  |
|                                        |           | name once copied into a witness table.    |
|                                        |           | The name starts with 0xFF because it is   |
|                                        |           | written in the protocol's context, where  |
|                                        |           | Self is the only generic parameter.       |
+----------------------------------------+-----------+-------------------------------------------+
| AssociatedConformanceAccessFunction,   | RelDirect | A mangled associated conformance          |
| BaseProtocol                           |           | referring to a default associated         |
|                                        |           | conformance accessor ($s…TN), plus 1.     |
+----------------------------------------+-----------+-------------------------------------------+
```

<a id="protocol-requirement-flags"></a>
#### `ProtocolRequirementFlags`

```
+-------+---------------------+--------------------------------------------------------------------+
| Bits  | Field               | Meaning                                                            |
+-------+---------------------+--------------------------------------------------------------------+
| 0–3   | Kind                | See below.                                                         |
+-------+---------------------+--------------------------------------------------------------------+
| 4     | IsInstance          | An instance member. Initializers are not instance members.         |
+-------+---------------------+--------------------------------------------------------------------+
| 5     | IsAsync             | For a coroutine kind, the coroutine is callee-allocated. For any   |
|       |                     | other function kind, the witness is async. Either way, the witness |
|       |                     | table slot holds a data pointer to a function pointer record       |
|       |                     | rather than a function.                                            |
+-------+---------------------+--------------------------------------------------------------------+
| 6–15  | —                   | Reserved.                                                          |
+-------+---------------------+--------------------------------------------------------------------+
| 16–31 | Extra discriminator | On arm64e, the pointer authentication discriminator for this       |
|       |                     | requirement's witness table slot. Zero on other targets.           |
+-------+---------------------+--------------------------------------------------------------------+
```

```
+------------+-------------------------------------+----------------------------------------------+
| Kind value | Kind                                | Witness table slot holds                     |
+------------+-------------------------------------+----------------------------------------------+
| 0          | BaseProtocol                        | The witness table for an inherited protocol. |
+------------+-------------------------------------+----------------------------------------------+
| 1          | Method                              | A function.                                  |
+------------+-------------------------------------+----------------------------------------------+
| 2          | Init                                | A function.                                  |
+------------+-------------------------------------+----------------------------------------------+
| 3          | Getter                              | A function.                                  |
+------------+-------------------------------------+----------------------------------------------+
| 4          | Setter                              | A function.                                  |
+------------+-------------------------------------+----------------------------------------------+
| 5          | ReadCoroutine                       | A coroutine.                                 |
+------------+-------------------------------------+----------------------------------------------+
| 6          | ModifyCoroutine                     | A coroutine.                                 |
+------------+-------------------------------------+----------------------------------------------+
| 7          | AssociatedTypeAccessFunction        | The associated type's metadata, or a mangled |
|            |                                     | name for it. See witness table.              |
+------------+-------------------------------------+----------------------------------------------+
| 8          | AssociatedConformanceAccessFunction | The witness table for an associated type's   |
|            |                                     | conformance, or a mangled reference to an    |
|            |                                     | accessor that produces it.                   |
+------------+-------------------------------------+----------------------------------------------+
```

Requirements are in the order `SILWitnessVisitor::visitProtocolDecl` in
[`include/swift/SIL/SILWitnessVisitor.h`](../../include/swift/SIL/SILWitnessVisitor.h)
visits them:

1. Conformance requirements from the requirement signature, in its canonical
   order: base protocols (requirements on `Self`), which sort first, then
   associated conformances. Protocols that don't need a witness table, such
   as `@objc` protocols, take no slot.
2. Associated types, except those that restate an inherited one.
3. The remaining members in declaration order.

<a id="requirement-descriptor-symbols"></a>
### Requirement descriptor symbols

The compiler defines aliases that point into a protocol descriptor, so other
modules can refer to individual requirements without knowing their index:

```
+--------------------------------------------+----------------------------------------------------+
| Symbol                                     | Points at                                          |
+--------------------------------------------+----------------------------------------------------+
| $s<protocol>TL                             | The requirements base descriptor: one              |
|                                            | ProtocolRequirement before the first requirement.  |
|                                            | Subtracting it from a requirement's address and    |
|                                            | dividing by 8 gives the witness table word index.  |
|                                            | Defined only if the protocol has requirements.     |
+--------------------------------------------+----------------------------------------------------+
| $s<protocol>P<member>Tq                    | A method descriptor: the requirement for a         |
|                                            | function. Defined only for resilient protocols.    |
+--------------------------------------------+----------------------------------------------------+
| $s<assoc-type-name><protocol>Tl            | An associated type descriptor.                     |
+--------------------------------------------+----------------------------------------------------+
| $s<subject><protocol><required-protocol>Tn | An associated conformance descriptor.              |
+--------------------------------------------+----------------------------------------------------+
| $s<protocol><base>Tb                       | A base conformance descriptor: the requirement for |
|                                            | an inherited protocol.                             |
+--------------------------------------------+----------------------------------------------------+
```

These are what compiled code passes to `swift_getAssociatedTypeWitness` and
`swift_getAssociatedConformanceWitness` (the requirement and the base
descriptor), what dispatch thunks for resilient protocols use, and what
[resilient witnesses](#resilient-witness) refer to.

<a id="protocol-conformance-record"></a>
## Protocol conformance record

Defined as `TargetProtocolConformanceRecord` in
[`include/swift/ABI/Metadata.h`](../../include/swift/ABI/Metadata.h).
Symbol: `$s<conformance>Hc` (private).

- **Emitted by:** the compiler, one per conformance descriptor that dynamic
  lookup can use (`IRGenModule::emitProtocolConformances`). Conformances of a
  protocol to another protocol get a descriptor but no record.
- **Read by:** the runtime (`swift_conformsToProtocol` in
  [`ProtocolConformance.cpp`](../../stdlib/public/runtime/ProtocolConformance.cpp)),
  dyld on Darwin, which precomputes conformance lookups for images in the
  shared cache and for some images outside it, and remote inspection
  (`TypeRefBuilder::collectAllConformances`).
- **Used for:** enumerating the conformances an image provides.

An array of these records forms the [conformance records section](#sections).

```
+--------+------+------------+----------------------------------+----------------------------------+
| Offset | Size | Field      | Encoding                         | Meaning                          |
+--------+------+------------+----------------------------------+----------------------------------+
| 0      | 4    | descriptor | RelDirect<ProtocolConformanceDes | The conformance. A descriptor is |
|        |      |            | criptor>, non-null               | always in the same image as its  |
|        |      |            |                                  | record, so the reference is      |
|        |      |            |                                  | direct.                          |
+--------+------+------------+----------------------------------+----------------------------------+
```

<a id="protocol-conformance-descriptor"></a>
## Protocol conformance descriptor

Defined as `TargetProtocolConformanceDescriptor` in
[`include/swift/ABI/Metadata.h`](../../include/swift/ABI/Metadata.h), flags as
`ConformanceFlags` in
[`MetadataValues.h`](../../include/swift/ABI/MetadataValues.h).
Symbol: `$s<conformance>Mc`; for the self-conformance of a protocol such as
`Error`, `$s<protocol>MS`.

- **Emitted by:** the compiler, in the module that declares the conformance,
  alongside its witness table (`ProtocolConformanceDescriptorBuilder` in
  [`lib/IRGen/GenProto.cpp`](../../lib/IRGen/GenProto.cpp), from
  `IRGenModule::emitSILWitnessTable`). Embedded Swift emits none.
- **Read by:** the runtime, dyld on Darwin, and remote inspection.
- **Used for:**
  - Dynamic conformance checks: `as?` casts to a protocol or existential,
    `is`, and resolving conformances named in mangled names.
  - Producing the witness table for a type, including instantiating one for
    a generic or resilient conformance (`swift_getWitnessTable` in
    [`Metadata.cpp`](../../stdlib/public/runtime/Metadata.cpp)).
  - Identifying the conformance a witness table came from, through word 0 of
    the [witness table](#witness-table). The runtime goes from a witness table
    to its protocol this way when resolving associated types.

```
+--------+--------+---------------------+-------------------------------+--------------------------+
| Offset | Size   | Field               | Encoding                      | Meaning                  |
+--------+--------+---------------------+-------------------------------+--------------------------+
| 0      | 4      | Protocol            | RelIndirectable<ProtocolDescr | The protocol conformed   |
|        |        |                     | iptor>, non-null              | to.                      |
+--------+--------+---------------------+-------------------------------+--------------------------+
| 4      | 4      | TypeRef             | TypeReference, interpreted by | The conforming type.     |
|        |        |                     | Flags bits 3–5                |                          |
+--------+--------+---------------------+-------------------------------+--------------------------+
| 8      | 4      | WitnessTablePattern | RelDirect<WitnessTable>,      | The witness table, or    |
|        |        |                     | nullable                      | the pattern the runtime  |
|        |        |                     |                               | copies to build one.     |
|        |        |                     |                               | Null for a conformance   |
|        |        |                     |                               | whose witnesses are all  |
|        |        |                     |                               | resilient.               |
+--------+--------+---------------------+-------------------------------+--------------------------+
| 12     | 4      | Flags               | ConformanceFlags              | Type reference kind, and |
|        |        |                     |                               | which trailing objects   |
|        |        |                     |                               | are present.             |
+--------+--------+---------------------+-------------------------------+--------------------------+
| 16     | 4      | retroactive context | RelIndirectable<ContextDescri | Present if               |
|        |        |                     | ptor>                         | IsRetroactive. The       |
|        |        |                     |                               | module descriptor of the |
|        |        |                     |                               | module declaring the     |
|        |        |                     |                               | conformance.             |
+--------+--------+---------------------+-------------------------------+--------------------------+
|        | 12 × n | conditional         | GenericRequirementDescriptor[ | Requirements the         |
|        |        | requirements        | NumConditionalRequirements]   | conforming type's        |
|        |        |                     |                               | generic arguments must   |
|        |        |                     |                               | satisfy, written in      |
|        |        |                     |                               | terms of the conforming  |
|        |        |                     |                               | type's generic           |
|        |        |                     |                               | parameters.              |
+--------+--------+---------------------+-------------------------------+--------------------------+
|        | 8 × p  | pack shapes         | GenericPackShapeDescriptor[Nu | Describes conditional    |
|        |        |                     | mConditionalPackDescriptors]  | requirements on          |
|        |        |                     |                               | parameter packs.         |
+--------+--------+---------------------+-------------------------------+--------------------------+
|        | 4      | resilient witnesses | uint32_t NumWitnesses         | Present if               |
|        |        | header              |                               | HasResilientWitnesses.   |
+--------+--------+---------------------+-------------------------------+--------------------------+
|        | 8 × w  | resilient witnesses | ResilientWitness[NumWitnesses | Present if               |
|        |        |                     | ]                             | HasResilientWitnesses.   |
+--------+--------+---------------------+-------------------------------+--------------------------+
|        | 12     | generic witness     | GenericWitnessTable           | Present if               |
|        |        | table               |                               | HasGenericWitnessTable.  |
+--------+--------+---------------------+-------------------------------+--------------------------+
|        | 8      | global actor        | GlobalActorReference          | Present if               |
|        |        |                     |                               | HasGlobalActorIsolation. |
+--------+--------+---------------------+-------------------------------+--------------------------+
```

The retroactive context is emitted but nothing in this repository reads it.

<a id="conformance-flags"></a>
### `ConformanceFlags`

```
+-------+-------------------------------+---------------------------------------------------------+
| Bits  | Field                         | Meaning                                                 |
+-------+-------------------------------+---------------------------------------------------------+
| 0–2   | —                             | Unused; always 0.                                       |
+-------+-------------------------------+---------------------------------------------------------+
| 3–5   | TypeReferenceKind             | How to interpret TypeRef. See type reference.           |
+-------+-------------------------------+---------------------------------------------------------+
| 6     | IsRetroactive                 | The conformance is declared in a module that defines    |
|       |                               | neither the protocol nor the type. Adds the retroactive |
|       |                               | context.                                                |
+-------+-------------------------------+---------------------------------------------------------+
| 7     | IsSynthesizedNonUnique        | The Clang importer synthesized this conformance for an  |
|       |                               | imported type, such as a C typedef with the             |
|       |                               | swift_wrapper attribute, so several images may contain  |
|       |                               | equivalent copies. The runtime uniques the resulting    |
|       |                               | witness tables (_getForeignWitnessTable).               |
+-------+-------------------------------+---------------------------------------------------------+
| 8–15  | NumConditionalRequirements    | Count of conditional requirements.                      |
+-------+-------------------------------+---------------------------------------------------------+
| 16    | HasResilientWitnesses         | Adds the resilient witnesses header and array.          |
+-------+-------------------------------+---------------------------------------------------------+
| 17    | HasGenericWitnessTable        | Adds the generic witness table.                         |
+-------+-------------------------------+---------------------------------------------------------+
| 18    | IsConformanceOfProtocol       | A conformance of one protocol to another: every type    |
|       |                               | conforming to the first gets a witness table for the    |
|       |                               | second. TypeRef refers to the extension that declares   |
|       |                               | it. These have no conformance record.                   |
+-------+-------------------------------+---------------------------------------------------------+
| 19    | HasGlobalActorIsolation       | The conformance is isolated to a global actor. Adds the |
|       |                               | global actor reference.                                 |
+-------+-------------------------------+---------------------------------------------------------+
| 20–23 | —                             | Reserved.                                               |
+-------+-------------------------------+---------------------------------------------------------+
| 24–31 | NumConditionalPackDescriptors | Count of pack shape descriptors.                        |
+-------+-------------------------------+---------------------------------------------------------+
```

<a id="type-reference"></a>
### Type reference

Defined as `TargetTypeReference` in
[`include/swift/ABI/MetadataRef.h`](../../include/swift/ABI/MetadataRef.h),
kinds as `TypeReferenceKind` in
[`MetadataValues.h`](../../include/swift/ABI/MetadataValues.h).

A 32-bit field whose interpretation depends on a separately stored kind. In a
conformance descriptor the kind is in `Flags` bits 3–5.

```
+------+------------------------+--------------------------------+---------------------------------+
| Kind | Name                   | Field encoding                 | Refers to                       |
+------+------------------------+--------------------------------+---------------------------------+
| 0    | DirectTypeDescriptor   | RelDirect<ContextDescriptor>   | A type context descriptor in    |
|      |                        |                                | the same image; a protocol      |
|      |                        |                                | descriptor for a                |
|      |                        |                                | self-conformance; an extension  |
|      |                        |                                | descriptor for a conformance of |
|      |                        |                                | a protocol.                     |
+------+------------------------+--------------------------------+---------------------------------+
| 1    | IndirectTypeDescriptor | RelDirect to a pointer-sized   | The same, defined in another    |
|      |                        | slot holding the descriptor's  | image. The slot is signed as    |
|      |                        | address                        | described under pointer         |
|      |                        |                                | authentication.                 |
+------+------------------------+--------------------------------+---------------------------------+
| 2    | DirectObjCClassName    | RelDirect<char>                | An Objective-C class without    |
|      |                        |                                | Swift metadata, by runtime      |
|      |                        |                                | name. The runtime looks it up   |
|      |                        |                                | with objc_lookUpClass.          |
+------+------------------------+--------------------------------+---------------------------------+
| 3    | IndirectObjCClass      | RelDirect to a slot holding an | An Objective-C class. The       |
|      |                        | Objective-C class pointer      | runtime accepts this kind, but  |
|      |                        |                                | the compiler doesn't emit it.   |
+------+------------------------+--------------------------------+---------------------------------+
```

Unlike a [`RelIndirectable`](#relative-indirectable-pointer) field, the
indirection here is chosen by the kind, not by the low bit.

<a id="resilient-witness"></a>
### Resilient witness

Defined as `TargetResilientWitness` in
[`include/swift/ABI/Metadata.h`](../../include/swift/ABI/Metadata.h).

A conformance to a resilient protocol defined in another module can't assume
the protocol's requirement order or count, both of which may change. It lists
its witnesses as (requirement, implementation) pairs instead, and the runtime
places each one by looking up the requirement's index.

```
+--------+------+-------------+---------------------------------+----------------------------------+
| Offset | Size | Field       | Encoding                        | Meaning                          |
+--------+------+-------------+---------------------------------+----------------------------------+
| 0      | 4    | Requirement | RelIndirectable<ProtocolRequire | The requirement, usually through |
|        |      |             | ment>, nullable                 | one of the requirement           |
|        |      |             |                                 | descriptor symbols in the        |
|        |      |             |                                 | protocol's module. The runtime   |
|        |      |             |                                 | skips a witness whose            |
|        |      |             |                                 | requirement resolves to null: a  |
|        |      |             |                                 | requirement introduced in a      |
|        |      |             |                                 | later version of the protocol    |
|        |      |             |                                 | than the one present at run      |
|        |      |             |                                 | time.                            |
+--------+------+-------------+---------------------------------+----------------------------------+
| 4      | 4    | Impl        | CompactFn or RelDirect<void>    | The witness, encoded as for      |
|        |      |             |                                 | DefaultImplementation, according |
|        |      |             |                                 | to the requirement's kind.       |
+--------+------+-------------+---------------------------------+----------------------------------+
```

The runtime aborts if a requirement points outside the protocol's requirement
array (`initializeResilientWitnessTable` in
[`Metadata.cpp`](../../stdlib/public/runtime/Metadata.cpp)).

<a id="generic-witness-table"></a>
### Generic witness table

Defined as `TargetGenericWitnessTable` in
[`include/swift/ABI/Metadata.h`](../../include/swift/ABI/Metadata.h).

Present when the conformance is *dependent*: its witness table can't be used
as emitted and the runtime must build one. Among other conditions, a
conformance is dependent if it is resilient, synthesized non-unique, or
conditional, or if an associated type or associated conformance depends on
the conforming type's generic arguments (`isDependentConformance` in
[`lib/IRGen/GenProto.cpp`](../../lib/IRGen/GenProto.cpp)).

```
+--------+------+--------------------------------+----------------+--------------------------------+
| Offset | Size | Field                          | Encoding       | Meaning                        |
+--------+------+--------------------------------+----------------+--------------------------------+
| 0      | 2    | WitnessTableSizeInWords        | uint16_t       | Words to copy from             |
|        |      |                                |                | WitnessTablePattern, including |
|        |      |                                |                | word 0.                        |
+--------+------+--------------------------------+----------------+--------------------------------+
| 2      | 2    | WitnessTablePrivateSizeInWords | uint16_t       | Bits 1–15: words of private    |
|        |      | AndRequiresInstantiation       |                | storage before the witness     |
|        |      |                                |                | table's address point. Bit 0:  |
|        |      |                                |                | requires instantiation, which  |
|        |      |                                |                | the compiler always sets.      |
+--------+------+--------------------------------+----------------+--------------------------------+
| 4      | 4    | Instantiator                   | CompactFn,     | Called as void(WitnessTable    |
|        |      |                                | nullable       | *table, const Metadata type,   |
|        |      |                                |                | const void  const              |
|        |      |                                |                | *instantiationArgs) after the  |
|        |      |                                |                | table is filled in, to compute |
|        |      |                                |                | witnesses that need the        |
|        |      |                                |                | conforming type.               |
+--------+------+--------------------------------+----------------+--------------------------------+
| 8      | 4    | PrivateData                    | RelDirect<void | Writable storage               |
|        |      |                                | *[16]>,        | ($s<conformance>McMK) where    |
|        |      |                                | nullable       | the runtime keeps its cache of |
|        |      |                                |                | instantiated tables. Null with |
|        |      |                                |                | -disable-preallocated-instanti |
|        |      |                                |                | ation-caches.                  |
+--------+------+--------------------------------+----------------+--------------------------------+
```

The runtime builds the table by allocating private storage plus the full
table size (`NumRequirements` + 1 words, which may exceed
`WitnessTableSizeInWords` if the protocol has grown), copying the pattern,
storing [conditional requirement](#protocol-conformance-descriptor) witness
tables into the private area, placing [resilient witnesses](#resilient-witness),
filling remaining slots from the protocol's
[default implementations](#protocol-requirement), and finally calling the
instantiator (`instantiateWitnessTable` in
[`Metadata.cpp`](../../stdlib/public/runtime/Metadata.cpp)). It uses the
pattern directly, with no instantiation, only if the table doesn't require
instantiation, has no resilient witnesses, private storage or instantiator,
and is exactly the protocol's size.

<a id="global-actor-reference"></a>
### Global actor reference

Defined as `TargetGlobalActorReference` in
[`include/swift/ABI/Metadata.h`](../../include/swift/ABI/Metadata.h).

```
+--------+------+-------------+---------------------------------+----------------------------------+
| Offset | Size | Field       | Encoding                        | Meaning                          |
+--------+------+-------------+---------------------------------+----------------------------------+
| 0      | 4    | type        | RelDirect<char>, non-null       | Mangled name of the global actor |
|        |      |             |                                 | type, in the conforming type's   |
|        |      |             |                                 | generic context.                 |
+--------+------+-------------+---------------------------------+----------------------------------+
| 4      | 4    | conformance | RelIndirectable<ProtocolConform | The global actor type's          |
|        |      |             | anceDescriptor>, non-null       | conformance to GlobalActor. An   |
|        |      |             |                                 | indirect slot is signed with the |
|        |      |             |                                 | ProtocolConformanceDescriptor    |
|        |      |             |                                 | discriminator.                   |
+--------+------+-------------+---------------------------------+----------------------------------+
```

The runtime checks this isolation against the current execution context when
a dynamic cast uses the conformance (`_checkWitnessTableIsolation` in
[`ProtocolConformance.cpp`](../../stdlib/public/runtime/ProtocolConformance.cpp)).

<a id="witness-table"></a>
## Witness table

Defined as `TargetWitnessTable` in
[`include/swift/ABI/Metadata.h`](../../include/swift/ABI/Metadata.h).
Symbols: `$s<conformance>WP` for a witness table, `$s<conformance>Wp` for a
pattern the runtime copies.

- **Emitted by:** the compiler, as a complete table or a pattern. The runtime
  creates instantiated tables for dependent conformances.
- **Read by:** compiled code, which calls witnesses through it, and the
  runtime.
- **Used for:** dispatching protocol requirements on a value whose conforming
  type is known only at run time.

A witness table is an array of pointer-sized words. Its address point is word
0; [private storage](#generic-witness-table), if any, precedes it.

```
+---------------------+-----------------------------------------------------------------------+
| Word                | Contents                                                              |
+---------------------+-----------------------------------------------------------------------+
| −k … −1             | Private storage: the witness tables for the conformance's conditional |
|                     | requirements that have a key argument, the first at word −1.          |
+---------------------+-----------------------------------------------------------------------+
| 0                   | Pointer to the conformance descriptor.                                |
+---------------------+-----------------------------------------------------------------------+
| 1 … NumRequirements | Witness for requirement i − 1 of the protocol descriptor.             |
+---------------------+-----------------------------------------------------------------------+
```

What each witness slot holds depends on the requirement's
[kind](#protocol-requirement-flags):

- Functions: a function pointer, or for async functions and callee-allocated
  coroutines, a pointer to the function pointer record.
- Base protocols: a pointer to the inherited conformance's witness table.
- Associated types: a type metadata pointer, or the address of a
  [mangled name](#mangled-names) plus 1 (`AssociatedTypeMangledNameBit`). A name starting with `0xFF` is written in
  the protocol's context, where `Self` is generic parameter 0; otherwise it is
  written in the conforming type's generic context. The runtime replaces the
  name with the resolved metadata once that metadata is complete, which is why
  a table with associated types is writable.
- Associated conformances: a witness table pointer, or the address of a
  [mangled associated conformance](#mangled-associated-conformance) plus 1.
  The runtime calls the accessor it names and caches the result in the slot.

<a id="mangled-associated-conformance"></a>
A *mangled associated conformance* is a 7-byte string, emitted by
`IRGenModule::getMangledAssociatedConformance` in
[`lib/IRGen/GenReflection.cpp`](../../lib/IRGen/GenReflection.cpp):

```
+--------+------+----------------------------------------------------------------------------------+
| Offset | Size | Contents                                                                         |
+--------+------+----------------------------------------------------------------------------------+
| 0      | 1    | 0xFF                                                                             |
+--------+------+----------------------------------------------------------------------------------+
| 1      | 1    | 7 for the conformance's own associated conformance accessor ($s…WT), 8 for the   |
|        |      | protocol's default accessor ($s…TN).                                             |
+--------+------+----------------------------------------------------------------------------------+
| 2      | 4    | CompactFn to the accessor, which has the signature WitnessTable *(const Metadata |
|        |      | *assocType, const Metadata *conformingType, const WitnessTable *wtable).         |
+--------+------+----------------------------------------------------------------------------------+
| 6      | 1    | 0                                                                                |
+--------+------+----------------------------------------------------------------------------------+
```

With `SWIFT_STDLIB_USE_RELATIVE_PROTOCOL_WITNESS_TABLES`, witness tables use
32-bit relative entries instead (`TargetRelativeWitnessTable`). That layout is
not covered here.

<a id="generic-requirement-descriptor"></a>
## Generic requirement descriptor

Defined as `TargetGenericRequirementDescriptor` in
[`include/swift/ABI/GenericContext.h`](../../include/swift/ABI/GenericContext.h),
flags as `GenericRequirementFlags` in
[`MetadataValues.h`](../../include/swift/ABI/MetadataValues.h).

One requirement of a generic signature. It appears in a
[protocol descriptor](#protocol-descriptor)'s requirement signature, a
[conformance descriptor](#protocol-conformance-descriptor)'s conditional
requirements, and the generic context of any generic context descriptor.
Emitted by `irgen::addGenericRequirements` in
[`lib/IRGen/GenMeta.cpp`](../../lib/IRGen/GenMeta.cpp), checked by
`_checkGenericRequirements` in
[`ProtocolConformance.cpp`](../../stdlib/public/runtime/ProtocolConformance.cpp).

```
+--------+------+---------+---------------------------+-------------------------------------------+
| Offset | Size | Field   | Encoding                  | Meaning                                   |
+--------+------+---------+---------------------------+-------------------------------------------+
| 0      | 4    | Flags   | GenericRequirementFlags   | Kind and flags.                           |
+--------+------+---------+---------------------------+-------------------------------------------+
| 4      | 4    | Param   | RelDirect<char>, non-null | Mangled name of the constrained type: a   |
|        |      |         |                           | generic parameter (x is depth 0, index 0) |
|        |      |         |                           | or a dependent member type.               |
+--------+------+---------+---------------------------+-------------------------------------------+
| 8      | 4    | (union) | depends on kind           | See below.                                |
+--------+------+---------+---------------------------+-------------------------------------------+
```

```
+-------------------+-------+----------------------------------------------------------------------+
| Kind              | Value | Field at offset 8                                                    |
+-------------------+-------+----------------------------------------------------------------------+
| Protocol          | 0     | Protocol: RelIndirectableIntPair<ProtocolDescriptor, bool>. Bit 0 is |
|                   |       | the indirect flag. Bit 1 set means the target is an Objective-C      |
|                   |       | protocol rather than a Swift protocol descriptor.                    |
+-------------------+-------+----------------------------------------------------------------------+
| SameType          | 1     | Type: RelDirect<char>, mangled name of the type Param must equal.    |
+-------------------+-------+----------------------------------------------------------------------+
| BaseClass         | 2     | Type: as for SameType, the class Param must inherit from.            |
+-------------------+-------+----------------------------------------------------------------------+
| SameConformance   | 3     | Conformance: RelIndirectable<ProtocolConformanceDescriptor>.         |
|                   |       | Defined, but the compiler doesn't emit it.                           |
+-------------------+-------+----------------------------------------------------------------------+
| SameShape         | 4     | Type: mangled name of a pack with the same shape as Param.           |
+-------------------+-------+----------------------------------------------------------------------+
| InvertedProtocols | 5     | uint16_t GenericParamIndex, then uint16_t InvertibleProtocolSet of   |
|                   |       | protocols whose check is suppressed. Index 0xFFFF means the          |
|                   |       | constraint applies to Param rather than to a generic parameter.      |
+-------------------+-------+----------------------------------------------------------------------+
| Layout            | 31    | uint32_t GenericRequirementLayoutKind; 0 is Class (an AnyObject      |
|                   |       | constraint).                                                         |
+-------------------+-------+----------------------------------------------------------------------+
```

Requirements on invertible protocols (`Copyable`, `Escapable`) are encoded as
`InvertedProtocols`. Marker protocols produce no requirement.

<a id="generic-requirement-flags"></a>
### `GenericRequirementFlags`

```
+------+--------------------+---------------------------------------------------------------------+
| Bits | Field              | Meaning                                                             |
+------+--------------------+---------------------------------------------------------------------+
| 0–4  | Kind               | See the table above.                                                |
+------+--------------------+---------------------------------------------------------------------+
| 5    | IsPackRequirement  | Param is a parameter pack; for a Protocol requirement the argument  |
|      |                    | is a witness table pack.                                            |
+------+--------------------+---------------------------------------------------------------------+
| 6    | —                  | Must be 0, for compatibility with runtimes before Swift 5.8.        |
+------+--------------------+---------------------------------------------------------------------+
| 7    | HasKeyArgument     | The requirement contributes an argument: for a Protocol requirement |
|      |                    | whose protocol needs a witness table, the witness table. In a       |
|      |                    | conformance, these become the witness table's private storage and   |
|      |                    | instantiation arguments.                                            |
+------+--------------------+---------------------------------------------------------------------+
| 8    | IsValueRequirement | Param is a value generic parameter.                                 |
+------+--------------------+---------------------------------------------------------------------+
| 9–31 | —                  | Reserved.                                                           |
+------+--------------------+---------------------------------------------------------------------+
```

<a id="generic-pack-shape-descriptor"></a>
### Generic pack shape descriptor

Defined as `GenericPackShapeDescriptor` in
[`include/swift/ABI/GenericContext.h`](../../include/swift/ABI/GenericContext.h).

```
+--------+------+------------+--------------------------------------------------------------------+
| Offset | Size | Field      | Meaning                                                            |
+--------+------+------------+--------------------------------------------------------------------+
| 0      | 2    | Kind       | GenericPackKind: 0 = metadata pack, 1 = witness table pack.        |
+--------+------+------------+--------------------------------------------------------------------+
| 2      | 2    | Index      | Position of the pack in the arguments array.                       |
+--------+------+------------+--------------------------------------------------------------------+
| 4      | 2    | ShapeClass | Equivalence class under the same-shape relation. The pack's length |
|        |      |            | is the generic argument at this index.                             |
+--------+------+------------+--------------------------------------------------------------------+
| 6      | 2    | Unused     | 0.                                                                 |
+--------+------+------------+--------------------------------------------------------------------+
```

Descriptors of kind 0 precede those of kind 1, and each group is sorted by
`Index`.

<a id="runtime-operations"></a>
## Runtime operations

**Registration.** As each image loads, the runtime appends its
[protocol records](#protocol-record) and
[conformance records](#protocol-conformance-record) sections to two lists
(`addImageProtocolsBlockCallback` in
[`MetadataLookup.cpp`](../../stdlib/public/runtime/MetadataLookup.cpp),
`addImageProtocolConformanceBlockCallback` in
[`ProtocolConformance.cpp`](../../stdlib/public/runtime/ProtocolConformance.cpp)).
Registering conformances clears the conformance cache, since earlier negative
results may no longer hold. On Darwin, conformance sections in the dyld shared
cache, or in images dyld has preoptimized, are skipped in favor of dyld's
precomputed tables, unless an image in the shared cache has been overridden.

**Conformance lookup.** `swift_conformsToProtocol(type, protocol)` returns a
witness table or null:

1. Consult dyld's precomputed tables, if active.
2. Consult the conformance cache. It maps (type metadata, protocol) to a
   witness table. For a generic type, it also maps (type descriptor,
   protocol) to the conformance descriptor found for an earlier
   instantiation, so later instantiations skip the scan and go straight to
   step 4.
3. Otherwise scan every registered [conformance record](#protocol-conformance-record).
   Skip descriptors whose `Protocol` isn't `protocol`. For the rest, compare
   the [type reference](#type-reference) against `type` and each of its
   superclasses: by context descriptor (using name equality for non-unique
   descriptors), or for Objective-C class references, by class metadata.
4. Take the match for the most-derived class. Check its
   [conditional requirements](#generic-requirement-descriptor) against the
   type's generic arguments, collecting the witness tables of those with key
   arguments, then call `swift_getWitnessTable`, which returns the static
   table or [instantiates](#generic-witness-table) one.
5. Cache the result, including negative results.

For an existential type of a single, non-class-bound protocol, the runtime
matches the protocol's descriptor, which is how self-conformances like
`any Error: Error` are found.

**Associated type access.** Compiled code calls
`swift_getAssociatedTypeWitness(request, wtable, type, $s<P>TL, $s<A><P>Tl)`.
The runtime takes the slot index from the difference between the two
[requirement](#protocol-requirement) addresses, and if the slot holds a
mangled name, demangles it and caches the metadata. The protocol, needed for
error messages and to resolve names in the protocol's context, comes from the
witness table's word 0 through the
[conformance descriptor](#protocol-conformance-descriptor).

<a id="worked-example"></a>
## Worked example

```swift
public protocol Named {
  var name: String { get }
}

public protocol Shape: Named {
  associatedtype Unit
  var area: Double { get }
  func describe() -> String
}

extension Shape {
  public func describe() -> String { "\(name): \(area)" }
}

public struct Square: Shape, Equatable {
  public typealias Unit = Int
  public var side: Double
  public var name: String { "square" }
  public var area: Double { side * side }
}

public struct Box<T> { public var value: T }
extension Box: Named where T: Named {
  public var name: String { value.name }
}
```

Compiled for arm64 macOS with `swiftc -emit-library -O
-enable-library-evolution -module-name ex`. Addresses are virtual addresses in
the resulting dylib.

### `Shape`'s protocol descriptor

`$s2ex5ShapeMp` at `0x11e8`, in `__TEXT,__constg_swiftt`:

```
000011e8: 00030043 ffffffd0 fffffef1 00000001
000011f8: 00000004 fffffeeb 00000080 ffffff1e
00001208: ffffffc0 00000000 00000000 00000007
00001218: 00000000 00000013 00000000 00000011
00001228: fffff658
```

```
+--------+----------------------------+-------------------------+------------------------------+
| Offset | Field                      | Raw                     | Decoded                      |
+--------+----------------------------+-------------------------+------------------------------+
| 0x00   | Flags                      | 0x00030043              | Kind 3 (protocol), unique.   |
|        |                            |                         | Kind-specific 0x0003: not    |
|        |                            |                         | class-constrained,           |
|        |                            |                         | resilient.                   |
+--------+----------------------------+-------------------------+------------------------------+
| 0x04   | Parent                     | 0xffffffd0              | 0x11bc, $s2exMXM, the module |
|        |                            |                         | descriptor for ex.           |
+--------+----------------------------+-------------------------+------------------------------+
| 0x08   | Name                       | 0xfffffef1              | "Shape"                      |
+--------+----------------------------+-------------------------+------------------------------+
| 0x0c   | NumRequirementsInSignature | 1                       |                              |
+--------+----------------------------+-------------------------+------------------------------+
| 0x10   | NumRequirements            | 4                       |                              |
+--------+----------------------------+-------------------------+------------------------------+
| 0x14   | AssociatedTypeNames        | 0xfffffeeb              | "Unit"                       |
+--------+----------------------------+-------------------------+------------------------------+
| 0x18   | requirement signature[0]   | 0x00000080, 0xffffff1e, | Protocol, key argument: x    |
|        |                            | 0xffffffc0              | (Self) conforms to 0x11c8,   |
|        |                            |                         | $s2ex5NamedMp.               |
+--------+----------------------------+-------------------------+------------------------------+
| 0x24   | requirements[0]            | 0x00000000, 0           | BaseProtocol (Named),        |
|        |                            |                         | $s2ex5ShapePAA5NamedTb.      |
|        |                            |                         | Witness table word 1.        |
+--------+----------------------------+-------------------------+------------------------------+
| 0x2c   | requirements[1]            | 0x00000007, 0           | AssociatedTypeAccessFunction |
|        |                            |                         | (Unit), $s4Unit2ex5ShapePTl. |
|        |                            |                         | Word 2.                      |
+--------+----------------------------+-------------------------+------------------------------+
| 0x34   | requirements[2]            | 0x00000013, 0           | Getter, instance (area),     |
|        |                            |                         | $s2ex5ShapeP4areaSdvgTq.     |
|        |                            |                         | Word 3.                      |
+--------+----------------------------+-------------------------+------------------------------+
| 0x3c   | requirements[3]            | 0x00000011, 0xfffff658  | Method, instance             |
|        |                            |                         | (describe()),                |
|        |                            |                         | $s2ex5ShapeP8describeSSyFTq. |
|        |                            |                         | Default implementation at    |
|        |                            |                         | 0x880,                       |
|        |                            |                         | $s2ex5ShapeP8describeSSyF,   |
|        |                            |                         | from the protocol extension. |
|        |                            |                         | Word 4.                      |
+--------+----------------------------+-------------------------+------------------------------+
```

`$s2ex5ShapeTL` is `0x1204`, 8 bytes before requirements[0]. Compiled for
arm64e, the requirement flags carry discriminators in their high halves: for
example `0x74b10011` for `describe()`.

### `Box: Named`, a conditional conformance

`$s2ex3BoxVyxGAA5NamedA2aERzlMc` at `0x1090`, in `__TEXT,__const`:

```
00001090: 00000138 000001b4 00002f78 00020100
000010a0: 00000080 0000007e 00000120 00030002
000010b0: 00000000 00006ffc
```

```
+--------+-----------------------+-------------------------+--------------------------------+
| Offset | Field                 | Raw                     | Decoded                        |
+--------+-----------------------+-------------------------+--------------------------------+
| 0x00   | Protocol              | 0x00000138              | Direct: 0x11c8, $s2ex5NamedMp. |
+--------+-----------------------+-------------------------+--------------------------------+
| 0x04   | TypeRef               | 0x000001b4              | Kind 0, direct: 0x1248,        |
|        |                       |                         | $s2ex3BoxVMn.                  |
+--------+-----------------------+-------------------------+--------------------------------+
| 0x08   | WitnessTablePattern   | 0x00002f78              | 0x4010, $s2ex3BoxVyxGAA5NamedA |
|        |                       |                         | 2aERzlWp, a 2-word pattern.    |
+--------+-----------------------+-------------------------+--------------------------------+
| 0x0c   | Flags                 | 0x00020100              | Type reference kind 0, one     |
|        |                       |                         | conditional requirement,       |
|        |                       |                         | generic witness table.         |
+--------+-----------------------+-------------------------+--------------------------------+
| 0x10   | conditional           | 0x00000080, 0x0000007e, | Protocol, key argument: x (T)  |
|        | requirement[0]        | 0x00000120              | conforms to $s2ex5NamedMp.     |
+--------+-----------------------+-------------------------+--------------------------------+
| 0x1c   | generic witness table | 0x0002, 0x0003          | 2 words to copy; 1 private     |
|        |                       |                         | word (for T: Named's witness   |
|        |                       |                         | table); requires               |
|        |                       |                         | instantiation.                 |
+--------+-----------------------+-------------------------+--------------------------------+
| 0x20   | Instantiator          | 0                       | None.                          |
+--------+-----------------------+-------------------------+--------------------------------+
| 0x24   | PrivateData           | 0x00006ffc              | 0x80b0, $s2ex3BoxVyxGAA5NamedA |
|        |                       |                         | 2aERzlMcMK, the instantiation  |
|        |                       |                         | cache.                         |
+--------+-----------------------+-------------------------+--------------------------------+
```

### `Square: Equatable`, a resilient conformance

`$s2ex6SquareVSQAAMc` at `0x1058`. `Equatable` is a resilient protocol in
another module, so the conformance names its one witness by requirement:

```
+--------+-----------------------------------+----------------+-----------------------------------+
| Offset | Field                             | Raw            | Decoded                           |
+--------+-----------------------------------+----------------+-----------------------------------+
| 0x00   | Protocol                          | 0x000030b1     | Bit 0 set, indirect: GOT slot     |
|        |                                   |                | 0x4108, bound to $sSQMp           |
|        |                                   |                | (Equatable) in libswiftCore.      |
+--------+-----------------------------------+----------------+-----------------------------------+
| 0x04   | TypeRef                           | 0x000001d0     | Kind 0, direct: $s2ex6SquareVMn.  |
+--------+-----------------------------------+----------------+-----------------------------------+
| 0x08   | WitnessTablePattern               | 0              | None: every witness is resilient. |
+--------+-----------------------------------+----------------+-----------------------------------+
| 0x0c   | Flags                             | 0x00030000     | Resilient witnesses, generic      |
|        |                                   |                | witness table.                    |
+--------+-----------------------------------+----------------+-----------------------------------+
| 0x10   | NumWitnesses                      | 1              |                                   |
+--------+-----------------------------------+----------------+-----------------------------------+
| 0x14   | resilient witness[0] .Requirement | 0x000030a5     | Indirect: GOT slot 0x4110, bound  |
|        |                                   |                | to $sSQ2eeoiySbx_xtFZTq, the      |
|        |                                   |                | method descriptor for ==.         |
+--------+-----------------------------------+----------------+-----------------------------------+
| 0x18   | .Impl                             | 0xfffff8fc     | 0x96c,                            |
|        |                                   |                | $s2ex6SquareV2eeoiySbAC_ACtFZ.    |
+--------+-----------------------------------+----------------+-----------------------------------+
| 0x1c   | generic witness table             | 0x0000, 0x0001 | Nothing to copy, no private       |
|        |                                   |                | storage. The runtime builds a     |
|        |                                   |                | table sized from Equatable's      |
|        |                                   |                | descriptor.                       |
+--------+-----------------------------------+----------------+-----------------------------------+
| 0x20   | Instantiator                      | 0              | None.                             |
+--------+-----------------------------------+----------------+-----------------------------------+
| 0x24   | PrivateData                       | 0x00006fb4     | $s2ex6SquareVSQAAMcMK.            |
+--------+-----------------------------------+----------------+-----------------------------------+
```

A conformance of a type from another image uses the indirect type reference
kind. For `extension Int: Named`, `Flags` is `0x00000008` (kind 1), and
`TypeRef` points at a GOT slot bound to `$sSiMn`.
