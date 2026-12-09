// RUN: %empty-directory(%t)
// RUN: %target-build-swift -lswiftSwiftReflectionTest %s -o %t/reflect_Enum_MultiPayload_nested_extra_tag
// RUN: %target-codesign %t/reflect_Enum_MultiPayload_nested_extra_tag

// RUN: %target-run %target-swift-reflection-test %t/reflect_Enum_MultiPayload_nested_extra_tag | tee /dev/stderr | %FileCheck %s --check-prefix=CHECK --check-prefix=CHECK-%target-ptrsize --dump-input=fail

// REQUIRES: reflection_test_support
// REQUIRES: executable_test
// UNSUPPORTED: use_os_stdlib
// UNSUPPORTED: asan

import SwiftReflectionTest

class C {}

// Inner's three payload cases need two tag bits, and its payload has no spare
// bits to hold them, so both go in an extra discriminator byte. The remaining
// six bits of that byte are spare, and Outer takes its own tag from them.
enum Inner {
  case a(C, UInt8)
  case b(C, UInt8)
  case c(C, UInt8)
}

enum Outer {
  case p(Inner)
  case q(Inner)
  case r(Inner)
  case s(Inner)
  case t(Inner)
}

let c = C()

reflect(enumValue: Outer.p(.a(c, 1)))

// CHECK: Reflecting an enum value.
// CHECK-NEXT: Type reference:
// CHECK-NEXT: (enum reflect_Enum_MultiPayload_nested_extra_tag.Outer)
// CHECK-NEXT: Value: .p(.a(_))

reflect(enumValue: Outer.q(.b(c, 2)))

// CHECK: Reflecting an enum value.
// CHECK-NEXT: Type reference:
// CHECK-NEXT: (enum reflect_Enum_MultiPayload_nested_extra_tag.Outer)
// CHECK-NEXT: Value: .q(.b(_))

reflect(enumValue: Outer.r(.c(c, 3)))

// CHECK: Reflecting an enum value.
// CHECK-NEXT: Type reference:
// CHECK-NEXT: (enum reflect_Enum_MultiPayload_nested_extra_tag.Outer)
// CHECK-NEXT: Value: .r(.c(_))

reflect(enumValue: Outer.s(.a(c, 4)))

// CHECK: Reflecting an enum value.
// CHECK-NEXT: Type reference:
// CHECK-NEXT: (enum reflect_Enum_MultiPayload_nested_extra_tag.Outer)
// CHECK-NEXT: Value: .s(.a(_))

reflect(enumValue: Outer.t(.b(c, 5)))

// CHECK: Reflecting an enum value.
// CHECK-NEXT: Type reference:
// CHECK-NEXT: (enum reflect_Enum_MultiPayload_nested_extra_tag.Outer)
// CHECK-NEXT: Value: .t(.b(_))

// An empty case in the inner enum makes its tag spill into the extra
// discriminator without the payload contributing spare bits of its own.
enum InnerWithEmpty {
  case a(AnyObject)
  case b(AnyObject)
  case c
}

enum OuterOfEmpty {
  case x(InnerWithEmpty)
  case y(InnerWithEmpty)
  case z(InnerWithEmpty)
}

reflect(enumValue: OuterOfEmpty.x(.a(c)))

// CHECK: Reflecting an enum value.
// CHECK-NEXT: Type reference:
// CHECK-NEXT: (enum reflect_Enum_MultiPayload_nested_extra_tag.OuterOfEmpty)
// CHECK-NEXT: Value: .x(.a(_))

reflect(enumValue: OuterOfEmpty.y(.b(c)))

// CHECK: Reflecting an enum value.
// CHECK-NEXT: Type reference:
// CHECK-NEXT: (enum reflect_Enum_MultiPayload_nested_extra_tag.OuterOfEmpty)
// CHECK-NEXT: Value: .y(.b(_))

reflect(enumValue: OuterOfEmpty.z(.c))

// CHECK: Reflecting an enum value.
// CHECK-NEXT: Type reference:
// CHECK-NEXT: (enum reflect_Enum_MultiPayload_nested_extra_tag.OuterOfEmpty)
// CHECK-NEXT: Value: .z(.c)

// A dynamically laid out multi-payload enum puts its tag after the payload. The
// tag bits above those needed to number the cases are spare, and a fixed-layout
// enum containing a concrete instance takes its own tag from them.
class D {}

enum DynamicInner<T> {
  case a(T)
  case b(D)
}

enum OuterOfDynamic {
  case x(D)
  case y(DynamicInner<Int>)
}

reflect(enum: OuterOfDynamic.y(.a(7)))

// CHECK: Reflecting an enum.
// CHECK: Type info:
// CHECK-64-NEXT: (multi_payload_enum size=9 alignment=8 stride=16 num_extra_inhabitants=126 bitwise_takable=1
// CHECK-32-NEXT: (multi_payload_enum size=5 alignment=4 stride=8 num_extra_inhabitants=126 bitwise_takable=1

reflect(enumValue: OuterOfDynamic.x(D()))

// CHECK: Reflecting an enum value.
// CHECK-NEXT: Type reference:
// CHECK-NEXT: (enum reflect_Enum_MultiPayload_nested_extra_tag.OuterOfDynamic)
// CHECK-NEXT: Value: .x(_)

reflect(enumValue: OuterOfDynamic.y(.a(7)))

// CHECK: Reflecting an enum value.
// CHECK-NEXT: Type reference:
// CHECK-NEXT: (enum reflect_Enum_MultiPayload_nested_extra_tag.OuterOfDynamic)
// CHECK-NEXT: Value: .y(.a(_))

reflect(enumValue: OuterOfDynamic.y(.b(D())))

// CHECK: Reflecting an enum value.
// CHECK-NEXT: Type reference:
// CHECK-NEXT: (enum reflect_Enum_MultiPayload_nested_extra_tag.OuterOfDynamic)
// CHECK-NEXT: Value: .y(.b(_))

enum WithDynamicInner {
  case a(DynamicInner<Int>)
  case b(D)
  case c
  case d
}

reflect(enum: WithDynamicInner.b(D()))

// CHECK: Reflecting an enum.
// CHECK: Type info:
// CHECK-64-NEXT: (multi_payload_enum size=9 alignment=8 stride=16 num_extra_inhabitants=125 bitwise_takable=1
// CHECK-32-NEXT: (multi_payload_enum size=5 alignment=4 stride=8 num_extra_inhabitants=125 bitwise_takable=1

reflect(enumValue: WithDynamicInner.a(.b(D())))

// CHECK: Reflecting an enum value.
// CHECK-NEXT: Type reference:
// CHECK-NEXT: (enum reflect_Enum_MultiPayload_nested_extra_tag.WithDynamicInner)
// CHECK-NEXT: Value: .a(.b(_))

reflect(enumValue: WithDynamicInner.b(D()))

// CHECK: Reflecting an enum value.
// CHECK-NEXT: Type reference:
// CHECK-NEXT: (enum reflect_Enum_MultiPayload_nested_extra_tag.WithDynamicInner)
// CHECK-NEXT: Value: .b(_)

reflect(enumValue: WithDynamicInner.c)

// CHECK: Reflecting an enum value.
// CHECK-NEXT: Type reference:
// CHECK-NEXT: (enum reflect_Enum_MultiPayload_nested_extra_tag.WithDynamicInner)
// CHECK-NEXT: Value: .c

reflect(enumValue: WithDynamicInner.d)

// CHECK: Reflecting an enum value.
// CHECK-NEXT: Type reference:
// CHECK-NEXT: (enum reflect_Enum_MultiPayload_nested_extra_tag.WithDynamicInner)
// CHECK-NEXT: Value: .d

doneReflecting()

// CHECK: Done.
