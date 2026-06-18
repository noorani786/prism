# frozen_string_literal: true

require "json"
require "net/http"
require "socket"
require "uri"

module Prism
  module GoogleAds
    class OAuthHelper
      SCOPE = "https://www.googleapis.com/auth/adwords"
      AUTH_URI = "https://accounts.google.com/o/oauth2/v2/auth"
      TOKEN_URI = "https://www.googleapis.com/oauth2/v3/token"

      class Error < StandardError; end

      def self.authorize!(port: ENV.fetch("GOOGLE_ADS_OAUTH_PORT", 8080).to_i)
        new(port: port).authorize!
      end

      def initialize(port:)
        @port = port
        @redirect_uri = "http://127.0.0.1:#{port}/"
        @client_id = ENV.fetch("GOOGLE_ADS_CLIENT_ID")
        @client_secret = ENV.fetch("GOOGLE_ADS_CLIENT_SECRET")
      end

      def authorize!
        puts <<~SETUP

          PRISM — Google Ads OAuth setup
          ============================
          Before running this task, confirm in Google Cloud Console:

          1. Google Ads API is enabled on your project
          2. OAuth consent screen includes scope: #{SCOPE}
          3. OAuth client type is **Desktop app** (recommended)
             OR Web app with redirect URI: #{@redirect_uri}
          4. GOOGLE_ADS_CLIENT_ID and GOOGLE_ADS_CLIENT_SECRET in .env match that client

        SETUP

        code = listen_for_authorization_code
        tokens = exchange_code_for_tokens(code)

        unless tokens["refresh_token"]
          raise Error, "No refresh_token returned. Revoke prior access at https://myaccount.google.com/permissions and re-run with prompt=consent."
        end

        print_success(tokens)
        tokens
      end

      private

      def listen_for_authorization_code
        server = TCPServer.new("127.0.0.1", @port)
        auth_url = build_auth_url

        puts "Opening browser for Google sign-in..."
        puts "If it does not open, visit this URL manually:\n\n#{auth_url}\n"

        open_browser(auth_url)

        socket = server.accept
        request_line = socket.gets
        socket.print success_response
        socket.close
        server.close

        query = URI.parse(request_line.split[1]).query
        params = URI.decode_www_form(query.to_s).to_h
        raise Error, "Authorization failed: #{params['error']} — #{params['error_description']}" if params["error"]
        raise Error, "No authorization code received" if params["code"].blank?

        params["code"]
      rescue Errno::EADDRINUSE
        raise Error, "Port #{@port} is in use. Set GOOGLE_ADS_OAUTH_PORT to another port and add http://127.0.0.1:PORT/ as a redirect URI in Google Cloud Console."
      end

      def build_auth_url
        URI(AUTH_URI).tap do |uri|
          uri.query = URI.encode_www_form(
            client_id: @client_id,
            redirect_uri: @redirect_uri,
            response_type: "code",
            scope: SCOPE,
            access_type: "offline",
            prompt: "consent",
            include_granted_scopes: "true"
          )
        end.to_s
      end

      def exchange_code_for_tokens(code)
        uri = URI(TOKEN_URI)
        response = Net::HTTP.post_form(
          uri,
          code: code,
          client_id: @client_id,
          client_secret: @client_secret,
          redirect_uri: @redirect_uri,
          grant_type: "authorization_code"
        )

        body = JSON.parse(response.body)
        if response.code.to_i >= 400
          error = body["error"]
          description = body["error_description"]
          hint = token_exchange_hint(error)
          raise Error, "Token exchange failed (#{error}): #{description}.#{hint}"
        end

        body
      rescue JSON::ParserError
        raise Error, "Token exchange failed with unexpected response: #{response.body}"
      end

      def token_exchange_hint(error)
        case error
        when "unauthorized_client"
          " Your client ID, client secret, and redirect URI must all belong to the same OAuth client. Use a Desktop app client, or add #{@redirect_uri} as an authorized redirect URI for Web clients."
        when "redirect_uri_mismatch"
          " Add #{@redirect_uri} to Authorized redirect URIs for this OAuth client in Google Cloud Console."
        else
          ""
        end
      end

      def print_success(tokens)
        puts "\n✓ OAuth successful\n"
        puts "Add this to your .env file:\n"
        puts "GOOGLE_ADS_REFRESH_TOKEN=#{tokens['refresh_token']}"
        puts "\nAccess token expires in #{tokens['expires_in']}s (the app refreshes automatically)."
        puts "\nVerify with: bin/rails prism:verify_google_ads"
      end

      def success_response
        <<~HTML
          HTTP/1.1 200 OK
          Content-Type: text/html; charset=utf-8
          Connection: close

          <!DOCTYPE html>
          <html>
            <body style="font-family: sans-serif; padding: 2rem;">
              <h1>Authorization successful</h1>
              <p>You can close this tab and return to your terminal.</p>
            </body>
          </html>
        HTML
      end

      def open_browser(url)
        return unless $stdout.tty?

        if RbConfig::CONFIG["host_os"] =~ /darwin/i
          system("open", url)
        elsif RbConfig::CONFIG["host_os"] =~ /linux/i
          system("xdg-open", url)
        else
          system("start", url)
        end
      end
    end
  end
end
