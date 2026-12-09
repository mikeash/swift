// RUN: %empty-directory(%t)
// RUN: %target-build-swift -lswiftSwiftReflectionTest %s -o %t/reflect_Enum_MultiPayload_many_empty_cases
// RUN: %target-codesign %t/reflect_Enum_MultiPayload_many_empty_cases

// RUN: %target-run %target-swift-reflection-test %t/reflect_Enum_MultiPayload_many_empty_cases | tee /dev/stderr | %FileCheck %s --check-prefix=CHECK --dump-input=fail

// REQUIRES: reflection_test_support
// REQUIRES: executable_test
// UNSUPPORTED: use_os_stdlib
// UNSUPPORTED: asan

// Verify projection of a dynamically laid out multi-payload enum whose
// non-payload cases need more than one extra tag value.

import SwiftReflectionTest

enum ManyEmptyCases<T> {
  case a(T)
  case b(T)
  case e0
  case e1
  case e2
  case e3
  case e4
  case e5
  case e6
  case e7
  case e8
  case e9
  case e10
  case e11
  case e12
  case e13
  case e14
  case e15
  case e16
  case e17
  case e18
  case e19
  case e20
  case e21
  case e22
  case e23
  case e24
  case e25
  case e26
  case e27
  case e28
  case e29
  case e30
  case e31
  case e32
  case e33
  case e34
  case e35
  case e36
  case e37
  case e38
  case e39
  case e40
  case e41
  case e42
  case e43
  case e44
  case e45
  case e46
  case e47
  case e48
  case e49
  case e50
  case e51
  case e52
  case e53
  case e54
  case e55
  case e56
  case e57
  case e58
  case e59
  case e60
  case e61
  case e62
  case e63
  case e64
  case e65
  case e66
  case e67
  case e68
  case e69
  case e70
  case e71
  case e72
  case e73
  case e74
  case e75
  case e76
  case e77
  case e78
  case e79
  case e80
  case e81
  case e82
  case e83
  case e84
  case e85
  case e86
  case e87
  case e88
  case e89
  case e90
  case e91
  case e92
  case e93
  case e94
  case e95
  case e96
  case e97
  case e98
  case e99
  case e100
  case e101
  case e102
  case e103
  case e104
  case e105
  case e106
  case e107
  case e108
  case e109
  case e110
  case e111
  case e112
  case e113
  case e114
  case e115
  case e116
  case e117
  case e118
  case e119
  case e120
  case e121
  case e122
  case e123
  case e124
  case e125
  case e126
  case e127
  case e128
  case e129
  case e130
  case e131
  case e132
  case e133
  case e134
  case e135
  case e136
  case e137
  case e138
  case e139
  case e140
  case e141
  case e142
  case e143
  case e144
  case e145
  case e146
  case e147
  case e148
  case e149
  case e150
  case e151
  case e152
  case e153
  case e154
  case e155
  case e156
  case e157
  case e158
  case e159
  case e160
  case e161
  case e162
  case e163
  case e164
  case e165
  case e166
  case e167
  case e168
  case e169
  case e170
  case e171
  case e172
  case e173
  case e174
  case e175
  case e176
  case e177
  case e178
  case e179
  case e180
  case e181
  case e182
  case e183
  case e184
  case e185
  case e186
  case e187
  case e188
  case e189
  case e190
  case e191
  case e192
  case e193
  case e194
  case e195
  case e196
  case e197
  case e198
  case e199
  case e200
  case e201
  case e202
  case e203
  case e204
  case e205
  case e206
  case e207
  case e208
  case e209
  case e210
  case e211
  case e212
  case e213
  case e214
  case e215
  case e216
  case e217
  case e218
  case e219
  case e220
  case e221
  case e222
  case e223
  case e224
  case e225
  case e226
  case e227
  case e228
  case e229
  case e230
  case e231
  case e232
  case e233
  case e234
  case e235
  case e236
  case e237
  case e238
  case e239
  case e240
  case e241
  case e242
  case e243
  case e244
  case e245
  case e246
  case e247
  case e248
  case e249
  case e250
  case e251
  case e252
  case e253
  case e254
  case e255
  case e256
  case e257
  case e258
  case e259
  case e260
  case e261
  case e262
  case e263
  case e264
  case e265
  case e266
  case e267
  case e268
  case e269
  case e270
  case e271
  case e272
  case e273
  case e274
  case e275
  case e276
  case e277
  case e278
  case e279
  case e280
  case e281
  case e282
  case e283
  case e284
  case e285
  case e286
  case e287
  case e288
  case e289
  case e290
  case e291
  case e292
  case e293
  case e294
  case e295
  case e296
  case e297
  case e298
  case e299
}

reflect(enum: ManyEmptyCases<UInt8>.e256)

// CHECK: Reflecting an enum.
// CHECK: Type info:
// CHECK-NEXT: (multi_payload_enum size=2 alignment=1 stride=2 num_extra_inhabitants=252 bitwise_takable=1

reflect(enumValue: ManyEmptyCases<UInt8>.b(7))

// CHECK: Reflecting an enum value.
// CHECK-NEXT: Type reference:
// CHECK-NEXT: (bound_generic_enum reflect_Enum_MultiPayload_many_empty_cases.ManyEmptyCases
// CHECK-NEXT:   (struct Swift.UInt8))
// CHECK-NEXT: Value: .b(_)

reflect(enumValue: ManyEmptyCases<UInt8>.e0)

// CHECK: Reflecting an enum value.
// CHECK-NEXT: Type reference:
// CHECK-NEXT: (bound_generic_enum reflect_Enum_MultiPayload_many_empty_cases.ManyEmptyCases
// CHECK-NEXT:   (struct Swift.UInt8))
// CHECK-NEXT: Value: .e0

reflect(enumValue: ManyEmptyCases<UInt8>.e255)

// CHECK: Reflecting an enum value.
// CHECK-NEXT: Type reference:
// CHECK-NEXT: (bound_generic_enum reflect_Enum_MultiPayload_many_empty_cases.ManyEmptyCases
// CHECK-NEXT:   (struct Swift.UInt8))
// CHECK-NEXT: Value: .e255

reflect(enumValue: ManyEmptyCases<UInt8>.e256)

// CHECK: Reflecting an enum value.
// CHECK-NEXT: Type reference:
// CHECK-NEXT: (bound_generic_enum reflect_Enum_MultiPayload_many_empty_cases.ManyEmptyCases
// CHECK-NEXT:   (struct Swift.UInt8))
// CHECK-NEXT: Value: .e256

reflect(enumValue: ManyEmptyCases<UInt8>.e299)

// CHECK: Reflecting an enum value.
// CHECK-NEXT: Type reference:
// CHECK-NEXT: (bound_generic_enum reflect_Enum_MultiPayload_many_empty_cases.ManyEmptyCases
// CHECK-NEXT:   (struct Swift.UInt8))
// CHECK-NEXT: Value: .e299

enum OuterOfMany {
  case x(ManyEmptyCases<UInt8>)
  case y(UInt8)
}

reflect(enum: OuterOfMany.x(.e256))

// CHECK: Reflecting an enum.
// CHECK: Type info:
// CHECK-NEXT: (multi_payload_enum size=2 alignment=1 stride=2 num_extra_inhabitants=62 bitwise_takable=1

reflect(enumValue: OuterOfMany.x(.e256))

// CHECK: Reflecting an enum value.
// CHECK-NEXT: Type reference:
// CHECK-NEXT: (enum reflect_Enum_MultiPayload_many_empty_cases.OuterOfMany)
// CHECK-NEXT: Value: .x(.e256)

reflect(enumValue: OuterOfMany.x(.e299))

// CHECK: Reflecting an enum value.
// CHECK-NEXT: Type reference:
// CHECK-NEXT: (enum reflect_Enum_MultiPayload_many_empty_cases.OuterOfMany)
// CHECK-NEXT: Value: .x(.e299)

reflect(enumValue: OuterOfMany.y(42))

// CHECK: Reflecting an enum value.
// CHECK-NEXT: Type reference:
// CHECK-NEXT: (enum reflect_Enum_MultiPayload_many_empty_cases.OuterOfMany)
// CHECK-NEXT: Value: .y(_)

doneReflecting()

// CHECK: Done.
