require "http"
require "json"
require "mime"
require "base64"
require "crypto/subtle"
require "openssl/hmac"
require "random/secure"
require "uri"

require "./yamada/request_body"
require "./yamada/accept"
require "./yamada/request"
require "./yamada/response"
require "./yamada/session"
require "./yamada/context"
require "./yamada/handler"
require "./yamada/plugin"
require "./yamada/plugins"
require "./yamada/route_set"
require "./yamada/application"

# A small, Ktor-inspired HTTP framework for Crystal.
module Yamada
  VERSION = "0.1.0"

  def self.application(&) : Application
    app = Application.new
    with app yield
    app
  end
end
