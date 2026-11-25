require 'spec_helper'
require 'web_mock'
require_relative '../app/cliente_http_de_api'

describe ClienteHttpDeApi do
  let(:url_base) { 'http://fake_url.com' }
  let(:usuario_url) { "#{url_base}/usuarios?telegram_id=141733544" }
  let(:logger) { instance_double(SemanticLogger::Logger, info: nil) }
  let(:cliente) { described_class.new(url_base:, logger:) }

  it 'issue-41: configura los límites de espera de la API' do
    expect(Faraday).to receive(:new).with(request: { open_timeout: 5, timeout: 5 }).and_call_original

    described_class.new(url_base:, logger:)
  end

  it 'le pasa a la API el correlation id del mensaje que se está procesando' do
    stub_request(:get, usuario_url).to_return(status: 200, body: '[]')
    Thread.current[:cid] = 'cid:141733544-7'

    cliente.pedir(:get, '/usuarios?telegram_id=141733544')

    expect(a_request(:get, usuario_url).with(headers: { 'cid' => 'cid:141733544-7' })).to have_been_made
  ensure
    Thread.current[:cid] = nil
  end

  it 'lanza ErrorDeApi si no puede conectarse con la API' do
    stub_request(:get, usuario_url).to_raise(Faraday::ConnectionFailed.new('API caída'))

    expect { cliente.pedir(:get, '/usuarios?telegram_id=141733544') }
      .to raise_error(ErrorDeApi, 'La API no respondió a GET /usuarios?telegram_id=141733544: Faraday::ConnectionFailed')
  end
end
