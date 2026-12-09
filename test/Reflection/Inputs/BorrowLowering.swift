import Builtin

public final class MyClass {}

public struct Empty<T> {}

public struct BorrowBox<T: AnyObject>: ~Escapable {
  public let b: Builtin.Borrow<T>
}

public enum WithBorrowBox<T: AnyObject>: ~Escapable {
  case a(BorrowBox<T>)
  case b(MyClass)
}

public struct BorrowEmpty<T>: ~Escapable {
  public let b: Builtin.Borrow<Empty<T>>
}

public enum WithBorrowEmpty<T>: ~Escapable {
  case a(BorrowEmpty<T>)
  case b(MyClass)
  case c(MyClass)
  case d
}
