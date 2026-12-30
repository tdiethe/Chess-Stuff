# Reports why a build may not be showing in TestFlight. Read-only. Workflow logs are public, so it
# prints states and counts, never names or email addresses.
require_relative 'check_app_store_access'

def fetch(path, query, jwt)
  status, body = get(path, query, jwt)
  return body if status == 200

  puts "::warning::#{path.split('/').first}: HTTP #{status} #{codes(body)}"
  { 'data' => [] }
end

def note(text) = puts("::notice::#{text}")

def report
  key = OpenSSL::PKey::EC.new(ENV['ASC_KEY_P8'].to_s.strip)
  jwt = token(key, ENV['ASC_KEY_ID'].strip, ENV['ASC_ISSUER_ID'].strip)
  app = fetch('apps', { 'filter[bundleId]' => BUNDLE_ID }, jwt)['data'].first or fail_with 'App not found'

  builds = fetch('builds', { 'filter[app]' => app['id'], 'sort' => '-uploadedDate', 'limit' => 3,
                             'include' => 'buildBetaDetail' }, jwt)
  note 'Apple lists no builds' if builds['data'].empty?
  builds['data'].each do |build|
    a = build['attributes']
    detail_id = build.dig('relationships', 'buildBetaDetail', 'data', 'id')
    detail = (builds['included'] || []).find { |i| i['type'] == 'buildBetaDetails' && i['id'] == detail_id }
    note "Build #{a['version']}: processing=#{a['processingState']} expired=#{a['expired']} " \
         "internal=#{detail&.dig('attributes', 'internalBuildState')} minimum iOS=#{a['minOsVersion']}"
  end

  groups = fetch('betaGroups', { 'filter[app]' => app['id'], 'limit' => 20 }, jwt)['data']
  note 'There are no testing groups' if groups.empty?
  groups.each_with_index do |group, i|
    a = group['attributes']
    attached = fetch("betaGroups/#{group['id']}/builds", { 'limit' => 20 }, jwt)['data']
    testers = fetch("betaGroups/#{group['id']}/betaTesters", { 'limit' => 50 }, jwt)['data']
    states = testers.map { |t| t.dig('attributes', 'state') || 'unknown' }.tally
    note "Group #{i + 1}: internal=#{a['isInternalGroup']} automatic=#{a['hasAccessToAllBuilds']} " \
         "builds=#{attached.map { |b| b.dig('attributes', 'version') }} testers=#{states}"
  end
end

report if $PROGRAM_NAME == __FILE__
