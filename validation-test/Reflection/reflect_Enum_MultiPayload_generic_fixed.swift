// RUN: %empty-directory(%t)
// RUN: %target-build-swift -Xfrontend -disable-availability-checking -lswiftSwiftReflectionTest %s -o %t/reflect_Enum_MultiPayload_generic_fixed
// RUN: %target-codesign %t/reflect_Enum_MultiPayload_generic_fixed

// RUN: %target-run %target-swift-reflection-test %t/reflect_Enum_MultiPayload_generic_fixed | tee /dev/stderr | %FileCheck %s --check-prefix=CHECK-%target-ptrsize --check-prefix=CHECK --dump-input=fail

// REQUIRES: reflection_test_support
// REQUIRES: executable_test
// REQUIRES: objc_interop
// UNSUPPORTED: use_os_stdlib
// UNSUPPORTED: asan

// Verify layout and projection of generic multi-payload enums with fixed-size
// payloads, class-bound archetypes, weak/unowned/unmanaged references,
// InlineArray, and statically empty generic types.

import SwiftReflectionTest

protocol Svc {}
struct S1: Svc {}

final class MyClass {}
final class Ser<S: Svc> {}
final class Coord<S: Svc> {}

struct Executors<S: Svc> {
  let por: Ser<S>
  let debug: Ser<S>?
}

enum Source<S: Svc> {
  case real(Executors<S>)
  case simulated(Coord<S>)
}

class Holder {
  let source: Source<S1>
  let after: MyClass

  init(_ source: Source<S1>, _ after: MyClass) {
    self.source = source
    self.after = after
  }
}

struct Wrap<T: AnyObject> {
  let obj: T
}

enum ClassBound<T: AnyObject> {
  case a(T)
  case b(MyClass)
}

enum GenericWithWrap<T: AnyObject> {
  case a(Wrap<T>)
  case b(MyClass)
}

enum ConcreteWithWrap {
  case a(Wrap<MyClass>)
  case b(MyClass)
}

struct WrapWithBool<T: AnyObject> {
  let obj: T
  let flag: Bool
}

enum WithWrapBool<T: AnyObject> {
  case a(WrapWithBool<T>)
  case b(MyClass, Bool)
}

protocol HasAssoc {
  associatedtype A: AnyObject
}

struct ImplAssoc: HasAssoc {
  typealias A = MyClass
}

enum WithAssoc<T: HasAssoc> {
  case a(T.A)
  case b(MyClass)
}

enum WithGenericTuple<T: AnyObject> {
  case a((T, Bool))
  case b((MyClass, Bool))
}

struct WrapUnowned<T: AnyObject> {
  unowned let obj: T
}

enum WithUnowned<T: AnyObject> {
  case a(WrapUnowned<T>)
  case b(MyClass)
}

struct WrapUnmanaged<T: AnyObject> {
  unowned(unsafe) let obj: T
}

enum WithUnmanaged<T: AnyObject> {
  case a(WrapUnmanaged<T>)
  case b(MyClass)
}

struct WrapWeak<T: AnyObject> {
  weak var obj: T?
}

enum WithWeak<T: AnyObject> {
  case a(WrapWeak<T>)
  case b(MyClass)
}

struct WrapWeakConcrete {
  weak var obj: MyClass?
}

enum ConcreteWithWeak {
  case a(WrapWeakConcrete)
  case b(MyClass)
}

enum SingleBox<T: AnyObject> {
  case only(T)
}

enum WithSingleBox<T: AnyObject> {
  case a(SingleBox<T>)
  case b(MyClass)
}

enum SingleBoxClass<S: Svc> {
  case only(Ser<S>)
}

enum WithSingleBoxClass<S: Svc> {
  case a(SingleBoxClass<S>)
  case b(Coord<S>)
}

struct Empty<T> {}

enum WithEmpty<T> {
  case a(Empty<T>)
  case b(MyClass)
}

enum WithEmptyTuple<T> {
  case a((Empty<T>, Void))
  case b(MyClass)
}

enum EmptyEnum<T> {}

enum WithEmptyEnum<T> {
  case a(EmptyEnum<T>)
  case b(MyClass)
}

enum SingleEmpty<T> {
  case only(Empty<T>)
}

enum WithSingleEmpty<T> {
  case a(SingleEmpty<T>)
  case b(MyClass)
}

enum WithMetatype<T> {
  case a(T.Type)
  case b(MyClass)
}

struct InnerWrap<U> {
  let x: U
}

enum WithNestedGeneric<S: Svc> {
  case a(InnerWrap<Ser<S>>)
  case b(Coord<S>)
}

enum WithInlineArrayArchetype<T: AnyObject> {
  case a(InlineArray<2, T>)
  case b(MyClass)
}

enum WithInlineArrayClass<S: Svc> {
  case a(InlineArray<2, Ser<S>>)
  case b(Coord<S>)
}

enum WithEmptyInlineArrayZero<T> {
  case a(InlineArray<0, T>)
  case b(MyClass)
}

enum WithInlineArrayEmptyElem<T> {
  case a(InlineArray<2, Empty<T>>)
  case b(MyClass)
}

struct WrapOptionalUnowned<T: AnyObject> {
  unowned var obj: T?
}

enum WithOptionalUnowned<T: AnyObject> {
  case a(WrapOptionalUnowned<T>)
  case b(MyClass)
}

struct WrapUnownedConcrete {
  unowned let obj: MyClass
}

enum ConcreteWithUnowned {
  case a(WrapUnownedConcrete)
  case b(MyClass)
}

protocol HasEmptyAssoc {
  associatedtype A
}

struct EmptyAssocBox<T>: HasEmptyAssoc {
  typealias A = Void
}

struct WrapEmptyAssoc<X: HasEmptyAssoc> {
  let val: X.A
}

enum WithEmptyAssoc<T> {
  case a(WrapEmptyAssoc<EmptyAssocBox<T>>)
  case b(MyClass)
}

protocol ClassProto: AnyObject {}
extension MyClass: ClassProto {}

struct WrapWeakExistential {
  weak var obj: (any ClassProto)?
  let flag: Bool
}

enum WithWeakExistential {
  case a(WrapWeakExistential)
  case b(MyClass, Bool)
}

struct WrapOptionalWeak {
  let opt: WrapWeakConcrete?
  let flag: Bool
}

enum WithOptionalWeak {
  case a(WrapOptionalWeak)
  case b(MyClass, Bool)
}

enum WithLargeInlineArray {
  case a(InlineArray<4097, Bool>)
  case b(MyClass)
}

struct WrapUnownedBool<T: AnyObject> {
  unowned let obj: T
  let flag: Bool
}

enum WithUnownedBool<T: AnyObject> {
  case a(WrapUnownedBool<T>)
  case b(MyClass, Bool)
}

enum WithThinMetatype<T> {
  case a(Empty<T>.Type)
  case b(MyClass)
}

struct PackStruct<each T> {
  let t: (repeat each T)
}

enum WithPack<T: AnyObject> {
  case a(PackStruct<T>)
  case b(MyClass)
}

class AssocBase<T>: HasEmptyAssoc {
  typealias A = Void
}

final class AssocSub<U>: AssocBase<U> {}

enum WithInheritedAssoc<T> {
  case a(WrapEmptyAssoc<AssocSub<T>>)
  case b(MyClass)
}

enum NestedClassBound<T: AnyObject> {
  case a(ClassBound<T>)
  case b(MyClass)
}

struct GenericBox<T> {
  let t: T
}

enum WithGenericBox<T> {
  case a(GenericBox<T>)
  case b(MyClass)
}

struct WrapUnownedExistential {
  unowned let obj: any ClassProto
}

enum WithOptionalUnownedExistential {
  case a(WrapUnownedExistential?)
  case b(MyClass)
}

struct LargeOptionalArrayAndClass {
  let opt: InlineArray<4097, Bool>?
  let c: MyClass
}

enum WithLargeOptionalArray {
  case a(LargeOptionalArrayAndClass)
  case b(MyClass)
}

// Concrete code lays out WithUnownedBool<MyClass> differently from the generic
// code that its metadata describes, so reflect a value built generically.
@inline(never)
func reflectUnownedBool<T: AnyObject>(_ t: T) {
  reflect(enum: WithUnownedBool<T>.a(WrapUnownedBool(obj: t, flag: true)))
  reflect(enum: WithUnownedBool<T>.b(m, false))
}

let m = MyClass()

reflect(object: Holder(.simulated(Coord<S1>()), m))

// CHECK: Reflecting an object.
// CHECK: Type reference:
// CHECK-NEXT: (class reflect_Enum_MultiPayload_generic_fixed.Holder)
// CHECK: Type info:
// CHECK-64-NEXT: (class_instance size=40 alignment=8 stride=40 num_extra_inhabitants=0 bitwise_takable=1
// CHECK-64-NEXT:   (field name=source offset=16
// CHECK-64-NEXT:     (multi_payload_enum size=16 alignment=8 stride=16 num_extra_inhabitants={{[0-9]+}} bitwise_takable=1
// CHECK-64:        (field name=after offset=32
// CHECK-32-NEXT: (class_instance size=20 alignment=4 stride=20 num_extra_inhabitants=0 bitwise_takable=1
// CHECK-32-NEXT:   (field name=source offset=8
// CHECK-32-NEXT:     (multi_payload_enum size=8 alignment=4 stride=8 num_extra_inhabitants={{[0-9]+}} bitwise_takable=1
// CHECK-32:        (field name=after offset=16

reflect(enum: Source<S1>.real(Executors(por: Ser<S1>(), debug: nil)))

// CHECK: Reflecting an enum.
// CHECK: Type info:
// CHECK-64-NEXT: (multi_payload_enum size=16 alignment=8 stride=16 num_extra_inhabitants={{[0-9]+}} bitwise_takable=1
// CHECK-32-NEXT: (multi_payload_enum size=8 alignment=4 stride=8 num_extra_inhabitants={{[0-9]+}} bitwise_takable=1
// CHECK: Enum value:
// CHECK-NEXT: (enum_value name=real index=0

reflect(enum: Source<S1>.simulated(Coord<S1>()))

// CHECK: Reflecting an enum.
// CHECK: Enum value:
// CHECK-NEXT: (enum_value name=simulated index=1

reflect(enum: Source<S1>?.none)

// CHECK: Reflecting an enum.
// CHECK: Type info:
// CHECK-64-NEXT: (single_payload_enum size=16 alignment=8 stride=16
// CHECK-32-NEXT: (single_payload_enum size=8 alignment=4 stride=8
// CHECK: Enum value:
// CHECK-NEXT: (enum_value name=none index=1)

reflect(enum: ClassBound<MyClass>.a(m))

// CHECK: Reflecting an enum.
// CHECK: Type info:
// CHECK-64-NEXT: (multi_payload_enum size=9 alignment=8 stride=16 num_extra_inhabitants=254 bitwise_takable=1
// CHECK-32-NEXT: (multi_payload_enum size=5 alignment=4 stride=8 num_extra_inhabitants=254 bitwise_takable=1
// CHECK: Enum value:
// CHECK-NEXT: (enum_value name=a index=0

reflect(enum: ClassBound<MyClass>.b(m))

// CHECK: Reflecting an enum.
// CHECK: Enum value:
// CHECK-NEXT: (enum_value name=b index=1

reflect(enum: ClassBound<MyClass>?.none)

// CHECK: Reflecting an enum.
// CHECK: Type info:
// CHECK-64-NEXT: (single_payload_enum size=9 alignment=8 stride=16 num_extra_inhabitants=253 bitwise_takable=1
// CHECK-32-NEXT: (single_payload_enum size=5 alignment=4 stride=8 num_extra_inhabitants=253 bitwise_takable=1
// CHECK: Enum value:
// CHECK-NEXT: (enum_value name=none index=1)

reflect(enum: GenericWithWrap<MyClass>.a(Wrap(obj: m)))

// CHECK: Reflecting an enum.
// CHECK: Type info:
// CHECK-64-NEXT: (multi_payload_enum size=9 alignment=8 stride=16 num_extra_inhabitants=254 bitwise_takable=1
// CHECK-32-NEXT: (multi_payload_enum size=5 alignment=4 stride=8 num_extra_inhabitants=254 bitwise_takable=1
// CHECK: Enum value:
// CHECK-NEXT: (enum_value name=a index=0

reflect(enum: GenericWithWrap<MyClass>.b(m))

// CHECK: Reflecting an enum.
// CHECK: Enum value:
// CHECK-NEXT: (enum_value name=b index=1

reflect(enum: ConcreteWithWrap.a(Wrap(obj: m)))

// CHECK: Reflecting an enum.
// CHECK: Type info:
// CHECK-64-NEXT: (multi_payload_enum size=8 alignment=8 stride=8 num_extra_inhabitants={{[0-9]+}} bitwise_takable=1
// CHECK-32-NEXT: (multi_payload_enum size=4 alignment=4 stride=4 num_extra_inhabitants={{[0-9]+}} bitwise_takable=1
// CHECK: Enum value:
// CHECK-NEXT: (enum_value name=a index=0

reflect(enum: ConcreteWithWrap.b(m))

// CHECK: Reflecting an enum.
// CHECK: Enum value:
// CHECK-NEXT: (enum_value name=b index=1

reflect(enum: WithWrapBool<MyClass>.a(WrapWithBool(obj: m, flag: true)))

// CHECK: Reflecting an enum.
// CHECK: Type info:
// CHECK-64-NEXT: (multi_payload_enum size=9 alignment=8 stride=16 num_extra_inhabitants=126 bitwise_takable=1
// CHECK-32-NEXT: (multi_payload_enum size=5 alignment=4 stride=8 num_extra_inhabitants=126 bitwise_takable=1
// CHECK: Enum value:
// CHECK-NEXT: (enum_value name=a index=0

reflect(enum: WithWrapBool<MyClass>.b(m, false))

// CHECK: Reflecting an enum.
// CHECK: Enum value:
// CHECK-NEXT: (enum_value name=b index=1

reflect(enum: WithWrapBool<MyClass>?.none)

// CHECK: Reflecting an enum.
// CHECK: Type info:
// CHECK-64-NEXT: (single_payload_enum size=9 alignment=8 stride=16 num_extra_inhabitants=125 bitwise_takable=1
// CHECK-32-NEXT: (single_payload_enum size=5 alignment=4 stride=8 num_extra_inhabitants=125 bitwise_takable=1
// CHECK: Enum value:
// CHECK-NEXT: (enum_value name=none index=1)

reflect(enum: WithAssoc<ImplAssoc>.a(m))

// CHECK: Reflecting an enum.
// CHECK: Type info:
// CHECK-64-NEXT: (multi_payload_enum size=9 alignment=8 stride=16 num_extra_inhabitants=254 bitwise_takable=1
// CHECK-32-NEXT: (multi_payload_enum size=5 alignment=4 stride=8 num_extra_inhabitants=254 bitwise_takable=1
// CHECK: Enum value:
// CHECK-NEXT: (enum_value name=a index=0

reflect(enum: WithAssoc<ImplAssoc>.b(m))

// CHECK: Reflecting an enum.
// CHECK: Enum value:
// CHECK-NEXT: (enum_value name=b index=1

reflect(enum: WithGenericTuple<MyClass>.a((m, true)))

// CHECK: Reflecting an enum.
// CHECK: Type info:
// CHECK-64-NEXT: (multi_payload_enum size=9 alignment=8 stride=16 num_extra_inhabitants=126 bitwise_takable=1
// CHECK-32-NEXT: (multi_payload_enum size=5 alignment=4 stride=8 num_extra_inhabitants=126 bitwise_takable=1
// CHECK: Enum value:
// CHECK-NEXT: (enum_value name=a index=0

reflect(enum: WithGenericTuple<MyClass>.b((m, false)))

// CHECK: Reflecting an enum.
// CHECK: Enum value:
// CHECK-NEXT: (enum_value name=b index=1

reflect(enum: WithUnowned<MyClass>.a(WrapUnowned(obj: m)))

// CHECK: Reflecting an enum.
// CHECK: Type info:
// CHECK-64-NEXT: (multi_payload_enum size=9 alignment=8 stride=16 num_extra_inhabitants=254 bitwise_takable=0
// CHECK-32-NEXT: (multi_payload_enum size=5 alignment=4 stride=8 num_extra_inhabitants=254 bitwise_takable=0
// CHECK: Enum value:
// CHECK-NEXT: (enum_value name=a index=0

reflect(enum: WithUnowned<MyClass>.b(m))

// CHECK: Reflecting an enum.
// CHECK: Enum value:
// CHECK-NEXT: (enum_value name=b index=1

reflect(enum: WithUnmanaged<MyClass>.a(WrapUnmanaged(obj: m)))

// CHECK: Reflecting an enum.
// CHECK: Type info:
// CHECK-64-NEXT: (multi_payload_enum size=8 alignment=8 stride=8 num_extra_inhabitants={{[0-9]+}} bitwise_takable=1
// CHECK-32-NEXT: (multi_payload_enum size=4 alignment=4 stride=4 num_extra_inhabitants={{[0-9]+}} bitwise_takable=1
// CHECK: Enum value:
// CHECK-NEXT: (enum_value name=a index=0

reflect(enum: WithUnmanaged<MyClass>.b(m))

// CHECK: Reflecting an enum.
// CHECK: Enum value:
// CHECK-NEXT: (enum_value name=b index=1

reflect(enum: WithWeak<MyClass>.a(WrapWeak(obj: m)))

// CHECK: Reflecting an enum.
// CHECK: Type info:
// CHECK-64-NEXT: (multi_payload_enum size=9 alignment=8 stride=16 num_extra_inhabitants=254 bitwise_takable=0
// CHECK-32-NEXT: (multi_payload_enum size=5 alignment=4 stride=8 num_extra_inhabitants=254 bitwise_takable=0
// CHECK: Enum value:
// CHECK-NEXT: (enum_value name=a index=0

reflect(enum: WithWeak<MyClass>.b(m))

// CHECK: Reflecting an enum.
// CHECK: Enum value:
// CHECK-NEXT: (enum_value name=b index=1

reflect(enum: ConcreteWithWeak.a(WrapWeakConcrete(obj: m)))

// CHECK: Reflecting an enum.
// CHECK: Type info:
// CHECK-64-NEXT: (multi_payload_enum size=9 alignment=8 stride=16 num_extra_inhabitants=254 bitwise_takable=0
// CHECK-32-NEXT: (multi_payload_enum size=5 alignment=4 stride=8 num_extra_inhabitants=254 bitwise_takable=0
// CHECK: Enum value:
// CHECK-NEXT: (enum_value name=a index=0

reflect(enum: ConcreteWithWeak.b(m))

// CHECK: Reflecting an enum.
// CHECK: Enum value:
// CHECK-NEXT: (enum_value name=b index=1

reflect(enum: WithSingleBox<MyClass>.a(.only(m)))

// CHECK: Reflecting an enum.
// CHECK: Type info:
// CHECK-64-NEXT: (multi_payload_enum size=9 alignment=8 stride=16 num_extra_inhabitants=254 bitwise_takable=1
// CHECK-32-NEXT: (multi_payload_enum size=5 alignment=4 stride=8 num_extra_inhabitants=254 bitwise_takable=1
// CHECK: Enum value:
// CHECK-NEXT: (enum_value name=a index=0

reflect(enum: WithSingleBox<MyClass>.b(m))

// CHECK: Reflecting an enum.
// CHECK: Enum value:
// CHECK-NEXT: (enum_value name=b index=1

reflect(enum: WithSingleBoxClass<S1>.a(.only(Ser<S1>())))

// CHECK: Reflecting an enum.
// CHECK: Type info:
// CHECK-64-NEXT: (multi_payload_enum size=8 alignment=8 stride=8 num_extra_inhabitants={{[0-9]+}} bitwise_takable=1
// CHECK-32-NEXT: (multi_payload_enum size=4 alignment=4 stride=4 num_extra_inhabitants={{[0-9]+}} bitwise_takable=1
// CHECK: Enum value:
// CHECK-NEXT: (enum_value name=a index=0

reflect(enum: WithSingleBoxClass<S1>.b(Coord<S1>()))

// CHECK: Reflecting an enum.
// CHECK: Enum value:
// CHECK-NEXT: (enum_value name=b index=1

reflect(enum: WithEmpty<Int>.a(Empty<Int>()))

// CHECK: Reflecting an enum.
// CHECK: Type info:
// CHECK-64-NEXT: (multi_payload_enum size=8 alignment=8 stride=8 num_extra_inhabitants={{[0-9]+}} bitwise_takable=1
// CHECK-32-NEXT: (multi_payload_enum size=4 alignment=4 stride=4 num_extra_inhabitants={{[0-9]+}} bitwise_takable=1
// CHECK: Enum value:
// CHECK-NEXT: (enum_value name=a index=1

reflect(enum: WithEmpty<Int>.b(m))

// CHECK: Reflecting an enum.
// CHECK: Enum value:
// CHECK-NEXT: (enum_value name=b index=0

reflect(enum: WithEmptyTuple<Int>.a((Empty<Int>(), ())))

// CHECK: Reflecting an enum.
// CHECK: Type info:
// CHECK-64-NEXT: (multi_payload_enum size=8 alignment=8 stride=8 num_extra_inhabitants={{[0-9]+}} bitwise_takable=1
// CHECK-32-NEXT: (multi_payload_enum size=4 alignment=4 stride=4 num_extra_inhabitants={{[0-9]+}} bitwise_takable=1
// CHECK: Enum value:
// CHECK-NEXT: (enum_value name=a index=1

reflect(enum: WithEmptyTuple<Int>.b(m))

// CHECK: Reflecting an enum.
// CHECK: Enum value:
// CHECK-NEXT: (enum_value name=b index=0

reflect(enum: WithEmptyEnum<Int>.b(m))

// CHECK: Reflecting an enum.
// CHECK: Type info:
// CHECK-64-NEXT: (multi_payload_enum size=8 alignment=8 stride=8 num_extra_inhabitants={{[0-9]+}} bitwise_takable=1
// CHECK-32-NEXT: (multi_payload_enum size=4 alignment=4 stride=4 num_extra_inhabitants={{[0-9]+}} bitwise_takable=1
// CHECK: Enum value:
// CHECK-NEXT: (enum_value name=b index=0

reflect(enum: WithSingleEmpty<Int>.a(.only(Empty<Int>())))

// CHECK: Reflecting an enum.
// CHECK: Type info:
// CHECK-64-NEXT: (multi_payload_enum size=8 alignment=8 stride=8 num_extra_inhabitants={{[0-9]+}} bitwise_takable=1
// CHECK-32-NEXT: (multi_payload_enum size=4 alignment=4 stride=4 num_extra_inhabitants={{[0-9]+}} bitwise_takable=1
// CHECK: Enum value:
// CHECK-NEXT: (enum_value name=a index=1

reflect(enum: WithSingleEmpty<Int>.b(m))

// CHECK: Reflecting an enum.
// CHECK: Enum value:
// CHECK-NEXT: (enum_value name=b index=0

reflect(enum: WithMetatype<Int>.a(Int.self))

// CHECK: Reflecting an enum.
// CHECK: Type info:
// CHECK-64-NEXT: (multi_payload_enum size=8 alignment=8 stride=8 num_extra_inhabitants={{[0-9]+}} bitwise_takable=1
// CHECK-32-NEXT: (multi_payload_enum size=4 alignment=4 stride=4 num_extra_inhabitants={{[0-9]+}} bitwise_takable=1
// CHECK: Enum value:
// CHECK-NEXT: (enum_value name=a index=0

reflect(enum: WithMetatype<Int>.b(m))

// CHECK: Reflecting an enum.
// CHECK: Enum value:
// CHECK-NEXT: (enum_value name=b index=1

reflect(enum: WithNestedGeneric<S1>.a(InnerWrap(x: Ser<S1>())))

// CHECK: Reflecting an enum.
// CHECK: Type info:
// CHECK-64-NEXT: (multi_payload_enum size=8 alignment=8 stride=8 num_extra_inhabitants={{[0-9]+}} bitwise_takable=1
// CHECK-32-NEXT: (multi_payload_enum size=4 alignment=4 stride=4 num_extra_inhabitants={{[0-9]+}} bitwise_takable=1
// CHECK: Enum value:
// CHECK-NEXT: (enum_value name=a index=0

reflect(enum: WithNestedGeneric<S1>.b(Coord<S1>()))

// CHECK: Reflecting an enum.
// CHECK: Enum value:
// CHECK-NEXT: (enum_value name=b index=1

reflect(enum: WithInlineArrayArchetype<MyClass>.a([m, m]))

// CHECK: Reflecting an enum.
// CHECK: Type info:
// CHECK-64-NEXT: (multi_payload_enum size=17 alignment=8 stride=24 num_extra_inhabitants=254 bitwise_takable=1
// CHECK-32-NEXT: (multi_payload_enum size=9 alignment=4 stride=12 num_extra_inhabitants=254 bitwise_takable=1
// CHECK: Enum value:
// CHECK-NEXT: (enum_value name=a index=0

reflect(enum: WithInlineArrayArchetype<MyClass>.b(m))

// CHECK: Reflecting an enum.
// CHECK: Enum value:
// CHECK-NEXT: (enum_value name=b index=1

reflect(enum: WithInlineArrayClass<S1>.a([Ser<S1>(), Ser<S1>()]))

// CHECK: Reflecting an enum.
// CHECK: Type info:
// CHECK-64-NEXT: (multi_payload_enum size=16 alignment=8 stride=16 num_extra_inhabitants={{[0-9]+}} bitwise_takable=1
// CHECK-32-NEXT: (multi_payload_enum size=8 alignment=4 stride=8 num_extra_inhabitants={{[0-9]+}} bitwise_takable=1
// CHECK: Enum value:
// CHECK-NEXT: (enum_value name=a index=0

reflect(enum: WithInlineArrayClass<S1>.b(Coord<S1>()))

// CHECK: Reflecting an enum.
// CHECK: Enum value:
// CHECK-NEXT: (enum_value name=b index=1

reflect(enum: WithEmptyInlineArrayZero<Int>.a([]))

// CHECK: Reflecting an enum.
// CHECK: Type info:
// CHECK-64-NEXT: (multi_payload_enum size=8 alignment=8 stride=8 num_extra_inhabitants={{[0-9]+}} bitwise_takable=1
// CHECK-32-NEXT: (multi_payload_enum size=4 alignment=4 stride=4 num_extra_inhabitants={{[0-9]+}} bitwise_takable=1
// CHECK: Enum value:
// CHECK-NEXT: (enum_value name=a index=1

reflect(enum: WithEmptyInlineArrayZero<Int>.b(m))

// CHECK: Reflecting an enum.
// CHECK: Enum value:
// CHECK-NEXT: (enum_value name=b index=0

reflect(enum: WithInlineArrayEmptyElem<Int>.a([Empty<Int>(), Empty<Int>()]))

// CHECK: Reflecting an enum.
// CHECK: Type info:
// CHECK-64-NEXT: (multi_payload_enum size=8 alignment=8 stride=8 num_extra_inhabitants={{[0-9]+}} bitwise_takable=1
// CHECK-32-NEXT: (multi_payload_enum size=4 alignment=4 stride=4 num_extra_inhabitants={{[0-9]+}} bitwise_takable=1
// CHECK: Enum value:
// CHECK-NEXT: (enum_value name=a index=0

reflect(enum: WithInlineArrayEmptyElem<Int>.b(m))

// CHECK: Reflecting an enum.
// CHECK: Enum value:
// CHECK-NEXT: (enum_value name=b index=1

reflect(enum: WithOptionalUnowned<MyClass>.a(WrapOptionalUnowned(obj: m)))

// CHECK: Reflecting an enum.
// CHECK: Type info:
// CHECK-64-NEXT: (multi_payload_enum size=9 alignment=8 stride=16 num_extra_inhabitants=254 bitwise_takable=0
// CHECK-32-NEXT: (multi_payload_enum size=5 alignment=4 stride=8 num_extra_inhabitants=254 bitwise_takable=0
// CHECK: Enum value:
// CHECK-NEXT: (enum_value name=a index=0

reflect(enum: WithOptionalUnowned<MyClass>.b(m))

// CHECK: Reflecting an enum.
// CHECK: Enum value:
// CHECK-NEXT: (enum_value name=b index=1

reflect(enum: ConcreteWithUnowned.a(WrapUnownedConcrete(obj: m)))

// CHECK: Reflecting an enum.
// CHECK: Type info:
// CHECK-64-NEXT: (multi_payload_enum size=9 alignment=8 stride=16 num_extra_inhabitants=254 bitwise_takable=1
// CHECK-32-NEXT: (multi_payload_enum size=5 alignment=4 stride=8 num_extra_inhabitants=254 bitwise_takable=1
// CHECK: Enum value:
// CHECK-NEXT: (enum_value name=a index=0

reflect(enum: ConcreteWithUnowned.b(m))

// CHECK: Reflecting an enum.
// CHECK: Enum value:
// CHECK-NEXT: (enum_value name=b index=1

reflect(enum: WithEmptyAssoc<Int>.a(WrapEmptyAssoc(val: ())))

// CHECK: Reflecting an enum.
// CHECK: Type info:
// CHECK-64-NEXT: (multi_payload_enum size=8 alignment=8 stride=8 num_extra_inhabitants={{[0-9]+}} bitwise_takable=1
// CHECK-32-NEXT: (multi_payload_enum size=4 alignment=4 stride=4 num_extra_inhabitants={{[0-9]+}} bitwise_takable=1
// CHECK: Enum value:
// CHECK-NEXT: (enum_value name=a index=1

reflect(enum: WithEmptyAssoc<Int>.b(m))

// CHECK: Reflecting an enum.
// CHECK: Enum value:
// CHECK-NEXT: (enum_value name=b index=0

reflect(enum: WithWeakExistential.a(WrapWeakExistential(obj: m, flag: true)))

// CHECK: Reflecting an enum.
// CHECK: Type info:
// CHECK-64-NEXT: (multi_payload_enum size=18 alignment=8 stride=24 num_extra_inhabitants=254 bitwise_takable=0
// CHECK-32-NEXT: (multi_payload_enum size=10 alignment=4 stride=12 num_extra_inhabitants=254 bitwise_takable=0
// CHECK: Enum value:
// CHECK-NEXT: (enum_value name=a index=0

reflect(enum: WithWeakExistential.b(m, false))

// CHECK: Reflecting an enum.
// CHECK: Enum value:
// CHECK-NEXT: (enum_value name=b index=1

reflect(enum: WithOptionalWeak.a(WrapOptionalWeak(opt: WrapWeakConcrete(obj: m), flag: true)))

// CHECK: Reflecting an enum.
// CHECK: Type info:
// CHECK-64-NEXT: (multi_payload_enum size=11 alignment=8 stride=16 num_extra_inhabitants=254 bitwise_takable=0
// CHECK-32-NEXT: (multi_payload_enum size=7 alignment=4 stride=8 num_extra_inhabitants=254 bitwise_takable=0
// CHECK: Enum value:
// CHECK-NEXT: (enum_value name=a index=0

reflect(enum: WithOptionalWeak.b(m, false))

// CHECK: Reflecting an enum.
// CHECK: Enum value:
// CHECK-NEXT: (enum_value name=b index=1

reflect(enum: WithLargeInlineArray.a(InlineArray(repeating: true)))

// CHECK: Reflecting an enum.
// CHECK: Type info:
// CHECK-64-NEXT: (multi_payload_enum size=4098 alignment=8 stride=4104 num_extra_inhabitants=254 bitwise_takable=1
// CHECK-32-NEXT: (multi_payload_enum size=4098 alignment=4 stride=4100 num_extra_inhabitants=254 bitwise_takable=1
// CHECK: Enum value:
// CHECK-NEXT: (enum_value name=a index=0

reflect(enum: WithLargeInlineArray.b(m))

// CHECK: Reflecting an enum.
// CHECK: Enum value:
// CHECK-NEXT: (enum_value name=b index=1

reflectUnownedBool(m)

// CHECK: Reflecting an enum.
// CHECK: Type info:
// CHECK-64-NEXT: (multi_payload_enum size=10 alignment=8 stride=16 num_extra_inhabitants=254 bitwise_takable=0
// CHECK-32-NEXT: (multi_payload_enum size=6 alignment=4 stride=8 num_extra_inhabitants=254 bitwise_takable=0
// CHECK: Enum value:
// CHECK-NEXT: (enum_value name=a index=0

// CHECK: Reflecting an enum.
// CHECK: Enum value:
// CHECK-NEXT: (enum_value name=b index=1

reflect(enum: WithThinMetatype<Int>.a(Empty<Int>.self))

// CHECK: Reflecting an enum.
// CHECK: Type info:
// CHECK-64-NEXT: (multi_payload_enum size=8 alignment=8 stride=8 num_extra_inhabitants={{[0-9]+}} bitwise_takable=1
// CHECK-32-NEXT: (multi_payload_enum size=4 alignment=4 stride=4 num_extra_inhabitants={{[0-9]+}} bitwise_takable=1
// CHECK: Enum value:
// CHECK-NEXT: (enum_value name=a index=1

reflect(enum: WithThinMetatype<Int>.b(m))

// CHECK: Reflecting an enum.
// CHECK: Enum value:
// CHECK-NEXT: (enum_value name=b index=0

reflect(enum: WithPack<MyClass>.a(PackStruct(t: m)))

// CHECK: Reflecting an enum.
// CHECK: Type info:
// CHECK-64-NEXT: (multi_payload_enum size=9 alignment=8 stride=16 num_extra_inhabitants=254 bitwise_takable=1
// CHECK-32-NEXT: (multi_payload_enum size=5 alignment=4 stride=8 num_extra_inhabitants=254 bitwise_takable=1
// CHECK: Enum value:
// CHECK-NEXT: (enum_value name=a index=0

reflect(enum: WithPack<MyClass>.b(m))

// CHECK: Reflecting an enum.
// CHECK: Enum value:
// CHECK-NEXT: (enum_value name=b index=1

reflect(enum: WithInheritedAssoc<Int>.a(WrapEmptyAssoc(val: ())))

// CHECK: Reflecting an enum.
// CHECK: Type info:
// CHECK-64-NEXT: (multi_payload_enum size=8 alignment=8 stride=8 num_extra_inhabitants={{[0-9]+}} bitwise_takable=1
// CHECK-32-NEXT: (multi_payload_enum size=4 alignment=4 stride=4 num_extra_inhabitants={{[0-9]+}} bitwise_takable=1
// CHECK: Enum value:
// CHECK-NEXT: (enum_value name=a index=1

reflect(enum: WithInheritedAssoc<Int>.b(m))

// CHECK: Reflecting an enum.
// CHECK: Enum value:
// CHECK-NEXT: (enum_value name=b index=0

reflect(enum: NestedClassBound<MyClass>.a(.b(m)))

// CHECK: Reflecting an enum.
// CHECK: Type info:
// CHECK-64-NEXT: (multi_payload_enum size=9 alignment=8 stride=16 num_extra_inhabitants=126 bitwise_takable=1
// CHECK-32-NEXT: (multi_payload_enum size=5 alignment=4 stride=8 num_extra_inhabitants=126 bitwise_takable=1
// CHECK: Enum value:
// CHECK-NEXT: (enum_value name=a index=0

reflect(enum: NestedClassBound<MyClass>.b(m))

// CHECK: Reflecting an enum.
// CHECK: Enum value:
// CHECK-NEXT: (enum_value name=b index=1

reflect(enum: WithGenericBox<Void>.a(GenericBox(t: ())))

// CHECK: Reflecting an enum.
// CHECK: Type info:
// CHECK-64-NEXT: (multi_payload_enum size=9 alignment=8 stride=16 num_extra_inhabitants=254 bitwise_takable=1
// CHECK-32-NEXT: (multi_payload_enum size=5 alignment=4 stride=8 num_extra_inhabitants=254 bitwise_takable=1
// CHECK: Enum value:
// CHECK-NEXT: (enum_value name=a index=0

reflect(enum: WithGenericBox<Void>.b(m))

// CHECK: Reflecting an enum.
// CHECK: Type info:
// CHECK-64-NEXT: (multi_payload_enum size=9 alignment=8 stride=16 num_extra_inhabitants=254 bitwise_takable=1
// CHECK-32-NEXT: (multi_payload_enum size=5 alignment=4 stride=8 num_extra_inhabitants=254 bitwise_takable=1
// CHECK: Enum value:
// CHECK-NEXT: (enum_value name=b index=1

reflect(enum: WithOptionalUnownedExistential.a(WrapUnownedExistential(obj: m)))

// CHECK: Reflecting an enum.
// CHECK: Type info:
// CHECK-64-NEXT: (multi_payload_enum size=17 alignment=8 stride=24 num_extra_inhabitants=254 bitwise_takable=0
// CHECK-32-NEXT: (multi_payload_enum size=9 alignment=4 stride=12 num_extra_inhabitants=254 bitwise_takable=0
// CHECK: Enum value:
// CHECK-NEXT: (enum_value name=a index=0

reflect(enum: WithOptionalUnownedExistential.b(m))

// CHECK: Reflecting an enum.
// CHECK: Type info:
// CHECK-64-NEXT: (multi_payload_enum size=17 alignment=8 stride=24 num_extra_inhabitants=254 bitwise_takable=0
// CHECK-32-NEXT: (multi_payload_enum size=9 alignment=4 stride=12 num_extra_inhabitants=254 bitwise_takable=0
// CHECK: Enum value:
// CHECK-NEXT: (enum_value name=b index=1

reflect(enum: WithLargeOptionalArray.a(
  LargeOptionalArrayAndClass(opt: InlineArray(repeating: true), c: m)))

// CHECK: Reflecting an enum.
// CHECK: Type info:
// CHECK-64-NEXT: (multi_payload_enum size=4113 alignment=8 stride=4120 num_extra_inhabitants=254 bitwise_takable=1
// CHECK-32-NEXT: (multi_payload_enum size=4105 alignment=4 stride=4108 num_extra_inhabitants=254 bitwise_takable=1
// CHECK: Enum value:
// CHECK-NEXT: (enum_value name=a index=0

reflect(enum: WithLargeOptionalArray.b(m))

// CHECK: Reflecting an enum.
// CHECK: Type info:
// CHECK-64-NEXT: (multi_payload_enum size=4113 alignment=8 stride=4120 num_extra_inhabitants=254 bitwise_takable=1
// CHECK-32-NEXT: (multi_payload_enum size=4105 alignment=4 stride=4108 num_extra_inhabitants=254 bitwise_takable=1
// CHECK: Enum value:
// CHECK-NEXT: (enum_value name=b index=1

doneReflecting()

// CHECK: Done.
