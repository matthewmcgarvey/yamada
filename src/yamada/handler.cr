module Yamada
  alias Handler = Proc(Context, Response)
  alias ExceptionHandler = Proc(Context, Exception, Response)
  alias ExceptionMatcher = Proc(Exception, Bool)
end
