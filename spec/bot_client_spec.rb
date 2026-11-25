require 'spec_helper'
require_relative 'helpers/bot_client_helpers'

describe 'BotClient' do
  include_context 'with simulated bot services'

  it 'should get a /version message and respond with current version' do
    when_i_send_text(token, '/version')
    then_i_get_text(token, Version.current)

    app = BotClient.new(token)

    app.run_once
  end

  describe 'errores' do
    it 'sigue funcionando si falla el procesamiento de un mensaje' do
      when_i_send_text(token, 'hola')
      allow_any_instance_of(Routes).to receive(:handle).and_raise(StandardError, 'error inesperado')

      expect { BotClient.new(token).run_once }.not_to raise_error
    end

    it 'sigue funcionando si un usuario bloquea al bot' do
      bot = { id: 7_156_000, is_bot: true, first_name: 'FiuFlix' }
      aviso = { chat: { id: 141_733_544, type: 'private' }, from: { id: 141_733_544, is_bot: false, first_name: 'Emilio' }, date: 1_557_782_998,
                old_chat_member: { status: 'member', user: bot }, new_chat_member: { status: 'kicked', until_date: 0, user: bot } }
      stub_request(:any, "https://api.telegram.org/bot#{token}/getUpdates")
        .to_return(body: { ok: true, result: [{ update_id: 693_981_730, my_chat_member: aviso }] }.to_json, status: 200)

      expect { BotClient.new(token).run_once }.not_to raise_error
    end
  end

  describe '#atender_una_vuelta' do
    it 'en cada vuelta atiende los mensajes y pregunta por las calificaciones pendientes' do
      when_i_send_text(token, '/version')
      respuesta = then_i_get_text(token, Version.current)
      when_api_has_pending_ratings([{ id: 1, telegram_id: 141_733_544, imdb_id: 'tt0133093', titulo: 'Matrix' }])
      stub_request(:patch, 'https://api.test/calificaciones/pendientes/1')
        .to_return(status: 200, body: { id: 1, telegram_id: 141_733_544, imdb_id: 'tt0133093', titulo: 'Matrix' }.to_json)
      pregunta = then_i_get_rating_question(token, '¿Qué te pareció Matrix?', 'tt0133093')

      BotClient.new(token).atender_una_vuelta(Telegram::Bot::Client.new(token))

      expect(respuesta).to have_been_requested
      expect(pregunta).to have_been_requested
    end
  end
end
