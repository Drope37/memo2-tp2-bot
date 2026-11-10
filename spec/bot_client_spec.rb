require 'spec_helper'
require 'web_mock'
# Uncomment to use VCR
# require 'vcr_helper'

require "#{File.dirname(__FILE__)}/../app/bot_client"

def when_i_send_text(token, message_text)
  body = { "ok": true, "result": [{ "update_id": 693_981_718,
                                    "message": { "message_id": 11,
                                                 "from": { "id": 141_733_544, "is_bot": false, "first_name": 'Emilio', "last_name": 'Gutter', "username": 'egutter', "language_code": 'en' },
                                                 "chat": { "id": 141_733_544, "first_name": 'Emilio', "last_name": 'Gutter', "username": 'egutter', "type": 'private' },
                                                 "date": 1_557_782_998, "text": message_text,
                                                 "entities": [{ "offset": 0, "length": 6, "type": 'bot_command' }] } }] }

  stub_request(:any, "https://api.telegram.org/bot#{token}/getUpdates")
    .to_return(body: body.to_json, status: 200, headers: { 'Content-Length' => 3 })
end

def when_i_send_keyboard_updates(token, message_text, inline_selection)
  body = {
    "ok": true, "result": [{
      "update_id": 866_033_907,
      "callback_query": { "id": '608740940475689651', "from": { "id": 141_733_544, "is_bot": false, "first_name": 'Emilio', "last_name": 'Gutter', "username": 'egutter', "language_code": 'en' },
                          "message": {
                            "message_id": 626,
                            "from": { "id": 715_612_264, "is_bot": true, "first_name": 'fiuba-memo2-prueba', "username": 'fiuba_memo2_bot' },
                            "chat": { "id": 141_733_544, "first_name": 'Emilio', "last_name": 'Gutter', "username": 'egutter', "type": 'private' },
                            "date": 1_595_282_006,
                            "text": message_text,
                            "reply_markup": {
                              "inline_keyboard": [
                                [{ "text": 'Jon Snow', "callback_data": '1' }],
                                [{ "text": 'Daenerys Targaryen', "callback_data": '2' }],
                                [{ "text": 'Ned Stark', "callback_data": '3' }]
                              ]
                            }
                          },
                          "chat_instance": '2671782303129352872',
                          "data": inline_selection }
    }]
  }

  stub_request(:any, "https://api.telegram.org/bot#{token}/getUpdates")
    .to_return(body: body.to_json, status: 200, headers: { 'Content-Length' => 3 })
end

def then_i_get_text(token, message_text)
  body = { "ok": true,
           "result": { "message_id": 12,
                       "from": { "id": 715_612_264, "is_bot": true, "first_name": 'fiuba-memo2-prueba', "username": 'fiuba_memo2_bot' },
                       "chat": { "id": 141_733_544, "first_name": 'Emilio', "last_name": 'Gutter', "username": 'egutter', "type": 'private' },
                       "date": 1_557_782_999, "text": message_text } }

  stub_request(:post, "https://api.telegram.org/bot#{token}/sendMessage")
    .with(
      body: { 'chat_id' => '141733544', 'text' => message_text }
    )
    .to_return(status: 200, body: body.to_json, headers: {})
end

def then_i_get_keyboard_message(token, message_text)
  body = { "ok": true,
           "result": { "message_id": 12,
                       "from": { "id": 715_612_264, "is_bot": true, "first_name": 'fiuba-memo2-prueba', "username": 'fiuba_memo2_bot' },
                       "chat": { "id": 141_733_544, "first_name": 'Emilio', "last_name": 'Gutter', "username": 'egutter', "type": 'private' },
                       "date": 1_557_782_999, "text": message_text } }

  stub_request(:post, "https://api.telegram.org/bot#{token}/sendMessage")
    .with(
      body: { 'chat_id' => '141733544',
              'reply_markup' => '{"inline_keyboard":[[{"text":"Jon Snow","callback_data":"1"},{"text":"Daenerys Targaryen","callback_data":"2"},{"text":"Ned Stark","callback_data":"3"}]]}',
              'text' => 'Quien se queda con el trono?' }
    )
    .to_return(status: 200, body: body.to_json, headers: {})
end

describe 'BotClient' do
  it 'should get a /version message and respond with current version' do
    token = 'fake_token'

    when_i_send_text(token, '/version')
    then_i_get_text(token, Version.current)

    app = BotClient.new(token)

    app.run_once
  end

  it 'should get a /say_hi message and respond with Hola Emilio' do
    token = 'fake_token'

    when_i_send_text(token, '/say_hi Emilio')
    then_i_get_text(token, 'Hola, Emilio')

    app = BotClient.new(token)

    app.run_once
  end

  it 'should get a /start message and respond with Hola' do
    token = 'fake_token'

    when_i_send_text(token, '/start')
    then_i_get_text(token, 'Hola, Emilio')

    app = BotClient.new(token)

    app.run_once
  end

  it 'should get a /stop message and respond with Chau' do
    token = 'fake_token'

    when_i_send_text(token, '/stop')
    then_i_get_text(token, 'Chau, egutter')

    app = BotClient.new(token)

    app.run_once
  end

  it 'should get a /tv message and respond with an inline keyboard' do
    token = 'fake_token'

    when_i_send_text(token, '/tv')
    then_i_get_keyboard_message(token, 'Quien se queda con el trono?')

    app = BotClient.new(token)

    app.run_once
  end

  it 'should get a "Quien se queda con el trono?" message and respond with' do
    token = 'fake_token'

    when_i_send_keyboard_updates(token, 'Quien se queda con el trono?', '2')
    then_i_get_text(token, 'A mi también me encantan los dragones!')

    app = BotClient.new(token)

    app.run_once
  end

  it 'should get an unknown message message and respond with Do not understand' do
    token = 'fake_token'

    when_i_send_text(token, '/unknown')
    then_i_get_text(token, 'Uh? No te entiendo! Me repetis la pregunta?')

    app = BotClient.new(token)

    app.run_once
  end

  describe 'errores' do
    it 'sigue funcionando si falla el procesamiento de un mensaje' do
      token = 'fake_token'
      when_i_send_text(token, 'hola')
      allow_any_instance_of(Routes).to receive(:handle).and_raise(StandardError, 'error inesperado')

      expect { BotClient.new(token).run_once }.not_to raise_error
    end
  end

  describe 'registro' do
    before :each do
      stub_const('ENV', ENV.to_hash.merge('API_URL' => 'https://api.test'))
    end

    it 'pide el mail a una cuenta nueva que inicia la conversación' do
      token = 'fake_token'
      user_url = 'https://api.test/usuarios/telegram/141733544'

      stub_request(:get, user_url).to_return(status: 404)

      when_i_send_text(token, 'hola')
      envio = then_i_get_text(token, '¡Hola! Soy el bot de FiuFlix 🎬 Para empezar, pasame el mail con el que estás registrado en Netflix.')

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'RU1: registra la cuenta con el mail que manda el usuario' do
      token = 'fake_token'
      stub_request(:post, 'https://api.test/usuarios')
        .with(body: { telegram_id: 141_733_544, email: 'juan@mail.com' }.to_json)
        .to_return(status: 201)

      when_i_send_text(token, 'juan@mail.com')
      envio = then_i_get_text(token, '¡Listo! Quedaste registrado con juan@mail.com.')

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'RU2: avisa que la cuenta ya está registrada si manda otro mail' do
      token = 'fake_token'
      stub_request(:post, 'https://api.test/usuarios')
        .with(body: { telegram_id: 141_733_544, email: 'otro@mail.com' }.to_json)
        .to_return(status: 409)

      when_i_send_text(token, 'otro@mail.com')
      envio = then_i_get_text(token, 'Esta cuenta de Telegram ya está registrada.')

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'avisa que hubo un problema técnico si la API falla al consultar la cuenta' do
      token = 'fake_token'
      stub_request(:get, 'https://api.test/usuarios/telegram/141733544').to_return(status: 500)

      when_i_send_text(token, 'hola')
      envio = then_i_get_text(token, 'Hubo un problema técnico, probá de nuevo más tarde.')

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'avisa que hubo un problema técnico si la API falla al registrar la cuenta' do
      token = 'fake_token'
      stub_request(:post, 'https://api.test/usuarios').to_return(status: 500)

      when_i_send_text(token, 'juan@mail.com')
      envio = then_i_get_text(token, 'Hubo un problema técnico, probá de nuevo más tarde.')

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end
  end

  describe 'novedades semanales' do
    before :each do
      stub_const('ENV', ENV.to_hash.merge('API_URL' => 'https://api.test'))
    end

    it 'NS1: muestra una novedad con su género' do
      token = 'fake_token'
      stub_request(:get, 'https://api.test/novedades/semanales')
        .with(query: { telegram_id: '141733544' })
        .to_return(status: 200, body: [{ titulo: 'Matrix', generos: ['Acción'] }].to_json)

      when_i_send_text(token, 'novedades')
      envio = then_i_get_text(token, "Novedades de la semana:\n- Matrix (Acción)")

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'NS7: avisa que no hay novedades' do
      token = 'fake_token'
      stub_request(:get, 'https://api.test/novedades/semanales')
        .with(query: { telegram_id: '141733544' })
        .to_return(status: 200, body: [].to_json)

      when_i_send_text(token, 'novedades')
      envio = then_i_get_text(token, 'No hay novedades esta semana.')

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'NS2 y NS8: muestra varias novedades en el orden en que las manda la API' do
      token = 'fake_token'
      novedades = [{ titulo: 'Matrix', generos: ['Ciencia ficción'] }, { titulo: 'Gladiador', generos: ['Acción'] },
                   { titulo: 'Duro de matar', generos: ['Acción'] }]
      stub_request(:get, 'https://api.test/novedades/semanales')
        .with(query: { telegram_id: '141733544' }).to_return(status: 200, body: novedades.to_json)

      when_i_send_text(token, 'novedades')
      envio = then_i_get_text(token, "Novedades de la semana:\n- Matrix (Ciencia ficción)\n- Gladiador (Acción)\n- Duro de matar (Acción)")

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'NS10: le pide el mail a una cuenta no registrada',
       skip: 'NS10 en curso: falta distinguir una cuenta no registrada' do
      token = 'fake_token'
      stub_request(:get, 'https://api.test/novedades/semanales')
        .with(query: { telegram_id: '141733544' })
        .to_return(status: 403, body: { error: 'El usuario no está registrado' }.to_json)

      when_i_send_text(token, 'novedades')
      envio = then_i_get_text(token, 'Para usar el bot, primero necesito tu mail. ¿Me lo pasás?')

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end
  end
end
