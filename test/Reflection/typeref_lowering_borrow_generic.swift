// Verify that fixed-layout generic multi-payload enums whose payloads contain
// Builtin.Borrow of a type parameter can be lowered.

// REQUIRES: swift_feature_BuiltinModule
// REQUIRES: swift_feature_Lifetimes
// REQUIRES: no_asan
// UNSUPPORTED: OS=xros
// UNSUPPORTED: CPU=arm64e

// RUN: %empty-directory(%t)
// RUN: %target-build-swift -enable-experimental-feature BuiltinModule -enable-experimental-feature Lifetimes %S/Inputs/BorrowLowering.swift -parse-as-library -emit-module -emit-library %no-fixup-chains -module-name BorrowLowering -o %t/%target-library-name(BorrowLowering)
// RUN: %target-swift-reflection-dump %t/%target-library-name(BorrowLowering) %platform-module-dir/%target-library-name(swiftCore) -dump-type-lowering < %s | %FileCheck %s --check-prefix=CHECK-%target-ptrsize --check-prefix=CHECK

14BorrowLowering04WithA3BoxOyAA7MyClassCG
// CHECK:      (bound_generic_enum BorrowLowering.WithBorrowBox
// CHECK-NEXT:   (class BorrowLowering.MyClass))
// CHECK-64-NEXT: (multi_payload_enum size=9 alignment=8 stride=16 num_extra_inhabitants=254 bitwise_takable=1
// CHECK-32-NEXT: (multi_payload_enum size=5 alignment=4 stride=8 num_extra_inhabitants=254 bitwise_takable=1

14BorrowLowering04WithA5EmptyOyAA7MyClassCG
// CHECK:      (bound_generic_enum BorrowLowering.WithBorrowEmpty
// CHECK-NEXT:   (class BorrowLowering.MyClass))
// CHECK-64-NEXT: (multi_payload_enum size=8 alignment=8 stride=8 num_extra_inhabitants={{[0-9]+}} bitwise_takable=1
// CHECK-32-NEXT: (multi_payload_enum size=4 alignment=4 stride=4 num_extra_inhabitants={{[0-9]+}} bitwise_takable=1
