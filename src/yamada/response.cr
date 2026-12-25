module Yamada
  class Response
    getter status : Int32
    getter body : String
    getter headers : Hash(String, String)

    def initialize(
      @body : String = "",
      @status : Int32 = 200,
      @headers : Hash(String, String) = Hash(String, String).new,
    )
    end
  end
end
