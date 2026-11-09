require 'spec_helper'
require_relative '../app/fiu_flix'
require_relative '../app/conector_api'

describe FiuFlix do
  it 'pide el mail a una cuenta no registrada' do
    conector_api = instance_double(ConectorApi)
    allow(conector_api).to receive(:registrado?).with('telegram', 141_733_544).and_return(false)

    expect(described_class.new(conector_api).necesita_mail?(141_733_544)).to be true
  end
end
