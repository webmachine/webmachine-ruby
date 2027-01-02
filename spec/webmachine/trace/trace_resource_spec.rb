require 'spec_helper'
require 'json'

describe Webmachine::Trace::TraceResource do
  include_context 'default resource'

  subject { described_class.new(request, response) }

  let(:payload) { '</script><script>alert(1)</script><!-- & "quoted" \\ é' }
  let(:trace) do
    [
      {type: :request, method: 'GET', path: '/', headers: {'x-foo' => payload}, body: payload},
      {type: :decision, decision: :b13},
      {type: :attempt, name: 'MyResource#service_available?', source: 'app.rb:1', args: [payload]},
      {type: :result, value: payload},
      {type: :response, code: '200', headers: {'x-bar' => payload}, body: payload}
    ]
  end

  describe '#encode_trace' do
    let(:encoded) { subject.encode_trace(trace) }

    it 'does not emit characters that are significant in HTML' do
      expect(encoded.join).not_to match(/[<>&]/)
    end

    it 'preserves the traced data' do
      treq, tres, decisions = encoded.map { |json| JSON.parse(json) }

      expect(treq).to eq('method' => 'GET', 'path' => '/', 'headers' => {'x-foo' => payload}, 'body' => payload)
      expect(tres).to eq('code' => '200', 'headers' => {'x-bar' => payload}, 'body' => payload)
      expect(decisions.first['calls'].first).to include('input' => [payload].inspect, 'output' => payload.inspect)
    end
  end

  describe '#produce_trace' do
    let(:uri) { URI.parse('http://localhost/trace/123') }

    before do
      allow(Webmachine::Trace).to receive(:fetch).and_return(trace)
    end

    it 'does not allow traced data to break out of the script element' do
      html = subject.produce_trace

      expect(html).to include('var request = {')
      expect(html).not_to include('<script>alert(1)')
      expect(html.scan('</script>').size).to eq(2)
    end
  end
end
