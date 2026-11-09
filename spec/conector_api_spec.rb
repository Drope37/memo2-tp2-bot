require 'spec_helper'
require 'web_mock'
require_relative '../app/conector_api'

describe ConectorApi do
  let(:api_url) { 'http://fake_url.com' }
  let(:usuario_url) { "#{api_url}/usuarios/telegram/141733544" } # URL de ejemplo para el usuario con ID 141733544
  let(:conector_api) { described_class.new(api_url) }

  it 'indica que la cuenta no esta registrada si la API responde 404' do
    stub_request(:get, usuario_url).to_return(status: 404)

    expect(conector_api.registrado?('telegram', 141_733_544)).to be false
  end

  it 'indica que la cuenta esta registrada si la API responde 200' do
    stub_request(:get, usuario_url).to_return(status: 200, body: '{"id": 141733544, "email": "user@example.com"}')

    expect(conector_api.registrado?('telegram', 141_733_544)).to be true
  end

  it 'no confunde un error de la API con una cuenta nueva' do
    stub_request(:get, usuario_url).to_return(status: 500)

    expect { conector_api.registrado?('telegram', 141_733_544) }
      .to raise_error('Error al consultar el registro: HTTP 500')
  end
end
