# Checks the App Store Connect secrets before a TestFlight build, and says which one is wrong.
# Reads ASC_KEY_ID, ASC_ISSUER_ID, ASC_KEY_P8 and APPLE_TEAM_ID. Never prints their values.
require 'json'
require 'net/http'
require 'openssl'

BUNDLE_ID = 'com.tomdiethe.xiangqi-puzzles'

def fail_with(message)
  puts "::error::#{message}"
  exit 1
end

def base64url(data) = [data].pack('m0').tr('+/', '-_').delete('=')

def token(key, key_id, issuer)
  now = Time.now.to_i
  header = { alg: 'ES256', kid: key_id, typ: 'JWT' }
  claims = { iss: issuer, iat: now, exp: now + 600, aud: 'appstoreconnect-v1' }
  input = [header, claims].map { |part| base64url(JSON.generate(part)) }.join('.')
  # JWTs carry the raw 32-byte r and s, not OpenSSL's DER encoding.
  der = key.sign(OpenSSL::Digest.new('SHA256'), input)
  raw = OpenSSL::ASN1.decode(der).value.map { |n| [n.value.to_s(16).rjust(64, '0')].pack('H*') }.join
  "#{input}.#{base64url(raw)}"
end

def get(path, query, jwt)
  uri = URI("https://api.appstoreconnect.apple.com/v1/#{path}")
  uri.query = URI.encode_www_form(query)
  request = Net::HTTP::Get.new(uri, 'Authorization' => "Bearer #{jwt}")
  response = Net::HTTP.start(uri.host, uri.port, use_ssl: true) { |http| http.request(request) }
  [response.code.to_i, (JSON.parse(response.body) rescue {})]
end

def codes(body) = (body['errors'] || []).map { |e| e['code'] }.join(', ')

def main
  key_id, issuer, team = %w[ASC_KEY_ID ASC_ISSUER_ID APPLE_TEAM_ID].map { |name| ENV[name].to_s.strip }
  pem = ENV['ASC_KEY_P8'].to_s.strip
  missing = { 'ASC_KEY_ID' => key_id, 'ASC_ISSUER_ID' => issuer, 'APPLE_TEAM_ID' => team, 'ASC_KEY_P8' => pem }
            .select { |_, value| value.empty? }.keys
  fail_with "Repository secrets not set: #{missing.join(', ')}" if missing.any?
  fail_with 'ASC_KEY_ID should be 10 capital letters and digits' unless key_id.match?(/\A[A-Z0-9]{10}\z/)
  fail_with 'APPLE_TEAM_ID should be 10 capital letters and digits' unless team.match?(/\A[A-Z0-9]{10}\z/)
  fail_with 'ASC_ISSUER_ID should be a long ID with dashes' unless issuer.match?(/\A\h{8}(-\h{4}){3}-\h{12}\z/)
  fail_with 'APPLE_TEAM_ID and ASC_KEY_ID are the same value' if team == key_id
  begin
    key = OpenSSL::PKey::EC.new(pem)
  rescue OpenSSL::PKey::PKeyError
    fail_with 'ASC_KEY_P8 is not a readable key. Paste the whole .p8 file, with its BEGIN and END lines'
  end
  jwt = token(key, key_id, issuer)

  status, body = get('apps', { 'filter[bundleId]' => BUNDLE_ID, 'limit' => 1 }, jwt)
  if status == 401
    fail_with 'Apple rejected the key. ASC_KEY_ID, ASC_ISSUER_ID and ASC_KEY_P8 must all come from ' \
              'the same active Team Key (not an Individual Key)'
  end
  fail_with "Apple would not list apps (HTTP #{status}: #{codes(body)})" unless status == 200
  puts 'Key accepted by App Store Connect'
  fail_with "This key's team has no app with bundle ID #{BUNDLE_ID}" if body['data'].empty?
  puts 'App found'

  status, body = get('bundleIds', { 'filter[identifier]' => BUNDLE_ID, 'limit' => 200 }, jwt)
  if status == 200
    entry = body['data'].find { |item| item.dig('attributes', 'identifier') == BUNDLE_ID }
    if entry && entry.dig('attributes', 'seedId') != team
      fail_with 'APPLE_TEAM_ID is not the team that owns the app. Copy it from Membership details ' \
                'at developer.apple.com, with the same team selected'
    end
    puts entry ? 'Team ID matches' : '::warning::Bundle ID is not registered, so the team ID was not checked'
  else
    puts "::warning::Could not check the team ID (HTTP #{status}: #{codes(body)})"
  end

  status, body = get('users', { 'limit' => 1 }, jwt)
  if status == 403
    fail_with 'The key does not have the Admin role, which cloud signing needs. Create a new Team Key with Admin access'
  end
  fail_with "Could not check the key's role (HTTP #{status}: #{codes(body)})" unless status == 200
  puts '::notice::Apple accepts the key, app, team and role'
end

main if $PROGRAM_NAME == __FILE__
