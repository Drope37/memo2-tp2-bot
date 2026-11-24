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

def when_i_send_sticker(token)
  body = { "ok": true, "result": [{ "update_id": 693_981_719,
                                    "message": { "message_id": 13,
                                                 "from": { "id": 141_733_544, "is_bot": false, "first_name": 'Emilio', "username": 'egutter' },
                                                 "chat": { "id": 141_733_544, "first_name": 'Emilio', "type": 'private' },
                                                 "date": 1_557_782_998,
                                                 "sticker": { "file_id": 'abc', "file_unique_id": 'abc', "type": 'regular',
                                                              "width": 512, "height": 512, "is_animated": false, "is_video": false } } }] }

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

def when_groq_answers(content)
  stub_request(:post, 'https://api.groq.com/openai/v1/chat/completions')
    .with(body: hash_including(messages: array_including(hash_including('role' => 'system', 'content' => ClasificadorGroq::INSTRUCCIONES))))
    .to_return(status: 200, body: { choices: [{ message: { content: } }] }.to_json)
end

def when_api_has_pending_ratings(pendientes)
  stub_request(:get, 'https://api.test/calificaciones/pendientes').to_return(status: 200, body: pendientes.to_json)
end

def then_i_get_rating_question(token, message_text, imdb_id)
  botones = (1..5).map { |puntaje| { text: puntaje.to_s, callback_data: "calificar:#{imdb_id}:#{puntaje}" } }
  body = { ok: true, result: { message_id: 12, date: 1_557_782_999, chat: { id: 141_733_544, type: 'private' }, text: message_text } }

  stub_request(:post, "https://api.telegram.org/bot#{token}/sendMessage")
    .with(body: { 'chat_id' => '141733544', 'text' => message_text, 'reply_markup' => { inline_keyboard: [botones] }.to_json })
    .to_return(status: 200, body: body.to_json, headers: {})
end

def when_i_tap_button(token, callback_data, texto_pregunta: '¿Qué te pareció Matrix?')
  body = { ok: true, result: [{ update_id: 693_981_720,
                                callback_query: { id: '4382bfdwdsb323b2d9',
                                                  from: { id: 141_733_544, is_bot: false, first_name: 'Emilio', username: 'egutter' },
                                                  message: { message_id: 12, date: 1_557_782_999, chat: { id: 141_733_544, type: 'private' },
                                                             text: texto_pregunta },
                                                  chat_instance: '2202426541398785', data: callback_data } }] }

  stub_request(:any, "https://api.telegram.org/bot#{token}/getUpdates")
    .to_return(body: body.to_json, status: 200, headers: { 'Content-Length' => 3 })
end

def when_groq_translates(texto, traduccion)
  stub_request(:post, 'https://api.groq.com/openai/v1/chat/completions')
    .with(body: /#{Regexp.escape(texto)}/)
    .to_return(status: 200, body: { choices: [{ message: { content: traduccion } }] }.to_json)
end

def when_groq_fails_to_translate(texto)
  stub_request(:post, 'https://api.groq.com/openai/v1/chat/completions')
    .with(body: /#{Regexp.escape(texto)}/)
    .to_return(status: 500, body: { error: { message: 'Internal Server Error' } }.to_json)
end

def then_i_answer_the_button(token)
  stub_request(:post, "https://api.telegram.org/bot#{token}/answerCallbackQuery")
    .with(body: { 'callback_query_id' => '4382bfdwdsb323b2d9' })
    .to_return(status: 200, body: { ok: true, result: true }.to_json)
end

def then_telegram_rejects_message(token, message_text)
  body = { ok: false, error_code: 403, description: 'Forbidden: bot was blocked by the user' }

  stub_request(:post, "https://api.telegram.org/bot#{token}/sendMessage")
    .with(body: hash_including('text' => message_text))
    .to_return(status: 403, body: body.to_json)
end

def then_telegram_rejects_photo(token, photo_url)
  body = { ok: false, error_code: 400, description: 'Bad Request: failed to get HTTP URL content' }

  stub_request(:post, "https://api.telegram.org/bot#{token}/sendPhoto")
    .with(body: { 'chat_id' => '141733544', 'photo' => photo_url })
    .to_return(status: 400, body: body.to_json)
end

def then_i_get_photo(token, photo_url)
  body = { ok: true,
           result: { message_id: 13, date: 1_557_782_999, chat: { id: 141_733_544, type: 'private' },
                     photo: [{ file_id: 'poster', file_unique_id: 'poster', width: 300, height: 444 }] } }

  stub_request(:post, "https://api.telegram.org/bot#{token}/sendPhoto")
    .with(body: { 'chat_id' => '141733544', 'photo' => photo_url })
    .to_return(status: 200, body: body.to_json, headers: {})
end

def then_i_get_options(token, message_text, botones)
  teclado = botones.map { |texto, dato| [{ text: texto, callback_data: dato }] }
  body = { ok: true, result: { message_id: 12, date: 1_557_782_999, chat: { id: 141_733_544, type: 'private' }, text: message_text } }

  stub_request(:post, "https://api.telegram.org/bot#{token}/sendMessage")
    .with(body: { 'chat_id' => '141733544', 'text' => message_text, 'reply_markup' => { inline_keyboard: teclado }.to_json })
    .to_return(status: 200, body: body.to_json, headers: {})
end

def then_i_get_keyboard(token, message_text, filas)
  teclado = filas.map { |fila| fila.map { |texto, dato| { text: texto, callback_data: dato } } }
  body = { ok: true, result: { message_id: 12, date: 1_557_782_999, chat: { id: 141_733_544, type: 'private' }, text: message_text } }

  stub_request(:post, "https://api.telegram.org/bot#{token}/sendMessage")
    .with(body: { 'chat_id' => '141733544', 'text' => message_text, 'reply_markup' => { inline_keyboard: teclado }.to_json })
    .to_return(status: 200, body: body.to_json, headers: {})
end

describe 'BotClient' do
  let(:pedidos_esperados) do
    <<~TEXTO.chomp
      • Las novedades de la semana: "¿qué hay de nuevo?"
      • Una recomendación de un género: "recomendame una de acción"
      • Una recomendación sin género: "recomendame algo"
      • Información de un contenido: "¿de qué se trata Gladiador?"
      • Ver tu lista para ver: "mostrame mi lista"
      • Agregar un contenido a tu lista: "agregá Dark a mi lista"

      Y cuando Netflix me avise que terminaste algo, te pregunto qué te pareció.
    TEXTO
  end

  it 'should get a /version message and respond with current version' do
    token = 'fake_token'

    when_i_send_text(token, '/version')
    then_i_get_text(token, Version.current)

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
      stub_const('ENV', ENV.to_hash.merge('API_URL' => 'https://api.test', 'GROQ_URL' => 'https://api.groq.com/openai/v1/chat/completions',
                                          'GROQ_API_KEY' => 'fake_groq_key', 'GROQ_MODEL' => 'modelo-de-prueba'))
    end

    it 'pide el mail a una cuenta nueva que inicia la conversación' do
      token = 'fake_token'
      user_url = 'https://api.test/usuarios?telegram_id=141733544'

      stub_request(:get, user_url).to_return(status: 200, body: '[]')

      when_i_send_text(token, 'hola')
      envio = then_i_get_text(token, '¡Hola! Soy el bot de FiuFlix 🎬 Para empezar, pasame el mail con el que estás registrado en Netflix.')

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'pide el mail a una cuenta nueva que manda /start' do
      token = 'fake_token'
      stub_request(:get, 'https://api.test/usuarios?telegram_id=141733544').to_return(status: 200, body: '[]')

      when_i_send_text(token, '/start')
      envio = then_i_get_text(token, Mensajes::MENSAJE_BIENVENIDA)

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'AY2: saluda por su nombre y muestra la ayuda cuando recibe /start' do
      token = 'fake_token'
      stub_request(:get, 'https://api.test/usuarios?telegram_id=141733544')
        .to_return(status: 200, body: [{ telegram_id: 141_733_544, email: 'juan@mail.com' }].to_json)

      when_i_send_text(token, '/start')
      envio = then_i_get_text(token, "¡Hola, Emilio!\n\nPodés pedirme:\n#{pedidos_esperados}")

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'pide el mail a una cuenta nueva que saluda con otras palabras' do
      token = 'fake_token'
      stub_request(:get, 'https://api.test/usuarios?telegram_id=141733544').to_return(status: 200, body: '[]')

      when_i_send_text(token, 'Hola, quiero usar FiuFlix')
      envio = then_i_get_text(token, Mensajes::MENSAJE_BIENVENIDA)

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'AY3: saluda por su nombre y muestra la ayuda cuando recibe un saludo' do
      token = 'fake_token'
      stub_request(:get, 'https://api.test/usuarios?telegram_id=141733544')
        .to_return(status: 200, body: [{ telegram_id: 141_733_544, email: 'juan@mail.com' }].to_json)

      when_i_send_text(token, 'Hola')
      envio = then_i_get_text(token, "¡Hola, Emilio!\n\nPodés pedirme:\n#{pedidos_esperados}")

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'pide el mail a una cuenta nueva que manda cualquier otra cosa' do
      token = 'fake_token'
      stub_request(:get, 'https://api.test/usuarios?telegram_id=141733544').to_return(status: 200, body: '[]')

      when_groq_answers('otra')
      when_i_send_text(token, 'quiero ver algo')
      envio = then_i_get_text(token, Mensajes::MENSAJE_BIENVENIDA)

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'pide el mail a una cuenta nueva que manda algo que no es texto' do
      token = 'fake_token'
      stub_request(:get, 'https://api.test/usuarios?telegram_id=141733544').to_return(status: 200, body: '[]')

      when_i_send_sticker(token)
      envio = then_i_get_text(token, Mensajes::MENSAJE_BIENVENIDA)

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
      stub_request(:get, 'https://api.test/usuarios?telegram_id=141733544').to_return(status: 500)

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

    it 'VR6: avisa que el mail no es válido' do
      token = 'fake_token'
      stub_request(:post, 'https://api.test/usuarios').to_return(status: 400, body: { error: 'El mail no tiene un formato válido' }.to_json)

      when_i_send_text(token, 'juan @mail.com')
      envio = then_i_get_text(token, 'Ese mail no es válido. Revisalo y mandámelo de nuevo.')

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'VR9: avisa que el mail ya está registrado con otra cuenta de Telegram' do
      token = 'fake_token'
      stub_request(:post, 'https://api.test/usuarios').to_return(status: 409, body: { error: 'El mail ya está registrado' }.to_json)

      when_i_send_text(token, 'juan@mail.com')
      envio = then_i_get_text(token, 'Ese mail ya está registrado con otra cuenta de Telegram.')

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
        .to_return(status: 200, body: [{ titulo: 'Matrix', generos: ['Acción'], capitulos_nuevos: false, temporada: nil }].to_json)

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
      novedades = [{ titulo: 'Matrix', generos: ['Ciencia ficción'], capitulos_nuevos: false, temporada: nil },
                   { titulo: 'Gladiador', generos: ['Acción'], capitulos_nuevos: false, temporada: nil },
                   { titulo: 'Duro de matar', generos: ['Acción'], capitulos_nuevos: false, temporada: nil }]
      stub_request(:get, 'https://api.test/novedades/semanales')
        .with(query: { telegram_id: '141733544' }).to_return(status: 200, body: novedades.to_json)

      when_i_send_text(token, 'novedades')
      envio = then_i_get_text(token, "Novedades de la semana:\n- Matrix (Ciencia ficción)\n- Gladiador (Acción)\n- Duro de matar (Acción)")

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'NS10: le pide el mail a una cuenta no registrada' do
      token = 'fake_token'
      stub_request(:get, 'https://api.test/novedades/semanales')
        .with(query: { telegram_id: '141733544' })
        .to_return(status: 403, body: { error: 'El usuario no está registrado' }.to_json)

      when_i_send_text(token, 'novedades')
      envio = then_i_get_text(token, 'Para usar el bot, primero necesito tu mail. ¿Me lo pasás?')

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'NS11: muestra los capítulos nuevos de una temporada de una serie' do
      token = 'fake_token'
      novedades = [{ titulo: 'Dark', generos: ['Ciencia ficción'], capitulos_nuevos: true, temporada: 2 }]
      stub_request(:get, 'https://api.test/novedades/semanales')
        .with(query: { telegram_id: '141733544' }).to_return(status: 200, body: novedades.to_json)

      when_i_send_text(token, 'novedades')
      envio = then_i_get_text(token, "Novedades de la semana:\n- Dark - Temporada 2 capítulos nuevos (Ciencia ficción)")

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'NS12: muestra los capítulos nuevos de una miniserie' do
      token = 'fake_token'
      novedades = [{ titulo: 'Chernobyl', generos: ['Drama'], capitulos_nuevos: true, temporada: nil }]
      stub_request(:get, 'https://api.test/novedades/semanales')
        .with(query: { telegram_id: '141733544' }).to_return(status: 200, body: novedades.to_json)

      when_i_send_text(token, 'novedades')
      envio = then_i_get_text(token, "Novedades de la semana:\n- Chernobyl - capítulos nuevos (Drama)")

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end
  end

  describe 'lenguaje natural' do
    before :each do
      stub_const('ENV', ENV.to_hash.merge('API_URL' => 'https://api.test', 'GROQ_URL' => 'https://api.groq.com/openai/v1/chat/completions',
                                          'GROQ_API_KEY' => 'fake_groq_key', 'GROQ_MODEL' => 'modelo-de-prueba'))
    end

    it 'LN1: muestra las novedades si se las piden con otras palabras' do
      token = 'fake_token'
      when_groq_answers('novedades_semanales')
      stub_request(:get, 'https://api.test/novedades/semanales')
        .with(query: { telegram_id: '141733544' })
        .to_return(status: 200, body: [{ titulo: 'Matrix', generos: ['Acción'], capitulos_nuevos: false, temporada: nil }].to_json)

      when_i_send_text(token, '¿qué hay de nuevo esta semana?')
      envio = then_i_get_text(token, "Novedades de la semana:\n- Matrix (Acción)")

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'pide el mail a una cuenta no registrada que pide las novedades con otras palabras' do
      token = 'fake_token'
      when_groq_answers('novedades_semanales')
      stub_request(:get, 'https://api.test/novedades/semanales')
        .with(query: { telegram_id: '141733544' })
        .to_return(status: 403, body: { error: 'La cuenta de Telegram no está registrada' }.to_json)

      when_i_send_text(token, '¿qué hay de nuevo esta semana?')
      envio = then_i_get_text(token, 'Para usar el bot, primero necesito tu mail. ¿Me lo pasás?')

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'AY1 (LN2): avisa que no puede ayudar y muestra qué se le puede pedir' do
      token = 'fake_token'
      when_groq_answers('otra')
      stub_request(:get, 'https://api.test/usuarios?telegram_id=141733544')
        .to_return(status: 200, body: [{ telegram_id: 141_733_544, email: 'juan@mail.com' }].to_json)

      when_i_send_text(token, '¿va a llover hoy?')
      envio = then_i_get_text(token, "No puedo ayudarte con eso, pero podés pedirme:\n#{pedidos_esperados}")

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'da la bienvenida a una cuenta no registrada que quiere registrarse con otras palabras' do
      token = 'fake_token'
      stub_request(:get, 'https://api.test/usuarios?telegram_id=141733544').to_return(status: 200, body: '[]')

      when_i_send_text(token, 'Hola, me quiero registrar')
      envio = then_i_get_text(token, '¡Hola! Soy el bot de FiuFlix 🎬 Para empezar, pasame el mail con el que estás registrado en Netflix.')

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'AY4: le pide el mail a una cuenta no registrada ante un pedido desconocido' do
      token = 'fake_token'
      when_groq_answers('otra')
      stub_request(:get, 'https://api.test/usuarios?telegram_id=141733544').to_return(status: 200, body: '[]')

      when_i_send_text(token, '¿va a llover hoy?')
      envio = then_i_get_text(token, '¡Hola! Soy el bot de FiuFlix 🎬 Para empezar, pasame el mail con el que estás registrado en Netflix.')

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'avisa que hubo un problema técnico si falla el clasificador' do
      token = 'fake_token'
      stub_request(:post, 'https://api.groq.com/openai/v1/chat/completions').to_return(status: 429)

      when_i_send_text(token, '¿qué hay de nuevo esta semana?')
      envio = then_i_get_text(token, 'Hubo un problema técnico, probá de nuevo más tarde.')

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end
  end

  describe 'calificar película' do
    before :each do
      stub_const('ENV', ENV.to_hash.merge('API_URL' => 'https://api.test'))
    end

    it 'pregunta qué le pareció una película pendiente, con botones del 1 al 5, y avisa a la API que ya preguntó' do
      token = 'fake_token'
      when_api_has_pending_ratings([{ id: 1, telegram_id: 141_733_544, imdb_id: 'tt0133093', titulo: 'Matrix' }])
      aviso = stub_request(:patch, 'https://api.test/calificaciones/pendientes/1').with(body: { preguntada: true }.to_json).to_return(status: 200)
      envio = then_i_get_rating_question(token, '¿Qué te pareció Matrix?', 'tt0133093')

      BotClient.new(token).preguntar_calificaciones_pendientes(Telegram::Bot::Client.new(token))

      expect(envio).to have_been_requested
      expect(aviso).to have_been_requested
    end

    it 'sigue con la siguiente pendiente si Telegram rechaza la pregunta de una' do
      token = 'fake_token'
      when_api_has_pending_ratings([{ id: 1, telegram_id: 141_733_544, imdb_id: 'tt0133093', titulo: 'Matrix' },
                                    { id: 2, telegram_id: 141_733_544, imdb_id: 'tt0120338', titulo: 'Titanic' }])
      then_telegram_rejects_message(token, '¿Qué te pareció Matrix?')
      then_i_get_rating_question(token, '¿Qué te pareció Titanic?', 'tt0120338')
      aviso_de_matrix = stub_request(:patch, 'https://api.test/calificaciones/pendientes/1')
      aviso_de_titanic = stub_request(:patch, 'https://api.test/calificaciones/pendientes/2').to_return(status: 200)

      BotClient.new(token).preguntar_calificaciones_pendientes(Telegram::Bot::Client.new(token))

      expect(aviso_de_titanic).to have_been_requested
      expect(aviso_de_matrix).not_to have_been_requested
    end

    it 'no se cae si la API no da las calificaciones pendientes' do
      token = 'fake_token'
      stub_request(:get, 'https://api.test/calificaciones/pendientes').to_return(status: 500)

      expect { BotClient.new(token).preguntar_calificaciones_pendientes(Telegram::Bot::Client.new(token)) }.not_to raise_error
    end

    it 'registra la calificación que elige el usuario con un botón y se la confirma' do
      token = 'fake_token'
      when_i_tap_button(token, 'calificar:tt0133093:4')
      calificacion = stub_request(:post, 'https://api.test/calificaciones')
                     .with(body: { telegram_id: 141_733_544, imdb_id: 'tt0133093', puntaje: 4 }.to_json)
                     .to_return(status: 201, body: { telegram_id: 141_733_544, imdb_id: 'tt0133093', puntaje: 4, titulo: 'Matrix' }.to_json)
      envio = then_i_get_text(token, '¡Gracias! Registré tu calificación de Matrix: 4.')
      respuesta_al_boton = then_i_answer_the_button(token)

      BotClient.new(token).run_once

      expect([calificacion, envio, respuesta_al_boton]).to all(have_been_requested)
    end

    it 'avisa que hubo un problema técnico si la API falla al registrar la calificación' do
      token = 'fake_token'
      when_i_tap_button(token, 'calificar:tt0133093:4')
      stub_request(:post, 'https://api.test/calificaciones').to_return(status: 500)
      envio = then_i_get_text(token, 'Hubo un problema técnico, probá de nuevo más tarde.')
      respuesta_al_boton = then_i_answer_the_button(token)

      BotClient.new(token).run_once

      expect([envio, respuesta_al_boton]).to all(have_been_requested)
    end

    it 'no se cae si la API no responde al pedir las calificaciones pendientes' do
      token = 'fake_token'
      stub_request(:get, 'https://api.test/calificaciones/pendientes').to_raise(Faraday::ConnectionFailed.new('API caída'))

      expect { BotClient.new(token).preguntar_calificaciones_pendientes(Telegram::Bot::Client.new(token)) }.not_to raise_error
    end

    it 'en cada vuelta atiende los mensajes y pregunta por las calificaciones pendientes' do
      token = 'fake_token'
      when_i_send_text(token, '/version')
      respuesta = then_i_get_text(token, Version.current)
      when_api_has_pending_ratings([{ id: 1, telegram_id: 141_733_544, imdb_id: 'tt0133093', titulo: 'Matrix' }])
      stub_request(:patch, 'https://api.test/calificaciones/pendientes/1').to_return(status: 200)
      pregunta = then_i_get_rating_question(token, '¿Qué te pareció Matrix?', 'tt0133093')

      BotClient.new(token).atender_una_vuelta(Telegram::Bot::Client.new(token))

      expect(respuesta).to have_been_requested
      expect(pregunta).to have_been_requested
    end

    it 'avisa que ya calificó la película si vuelve a tocar un botón' do
      token = 'fake_token'
      when_i_tap_button(token, 'calificar:tt0133093:2')
      stub_request(:post, 'https://api.test/calificaciones').to_return(status: 409, body: { error: 'El contenido ya fue calificado' }.to_json)
      envio = then_i_get_text(token, 'Ya calificaste Matrix.')
      respuesta_al_boton = then_i_answer_the_button(token)

      BotClient.new(token).run_once

      expect([envio, respuesta_al_boton]).to all(have_been_requested)
    end
  end

  describe 'calificar miniserie' do
    before :each do
      stub_const('ENV', ENV.to_hash.merge('API_URL' => 'https://api.test'))
    end

    it 'pregunta por una miniserie con botones del 1 al 5 y marca la pendiente como preguntada' do
      token = 'fake_token'
      when_api_has_pending_ratings([{ id: 7, telegram_id: 141_733_544, imdb_id: 'tt1234567', titulo: 'Chernobyl' }])
      pregunta = then_i_get_rating_question(token, '¿Qué te pareció Chernobyl?', 'tt1234567')
      aviso = stub_request(:patch, 'https://api.test/calificaciones/pendientes/7')
              .with(body: { preguntada: true }.to_json)
              .to_return(status: 200)

      BotClient.new(token).preguntar_calificaciones_pendientes(Telegram::Bot::Client.new(token))

      expect(pregunta).to have_been_requested
      expect(aviso).to have_been_requested
    end

    it 'registra la calificación de la miniserie y se la confirma al usuario' do
      token = 'fake_token'
      when_i_tap_button(token, 'calificar:tt1234567:5', texto_pregunta: '¿Qué te pareció Chernobyl?')
      calificacion = stub_request(:post, 'https://api.test/calificaciones')
                     .with(body: { telegram_id: 141_733_544, imdb_id: 'tt1234567', puntaje: 5 }.to_json)
                     .to_return(status: 201, body: { telegram_id: 141_733_544, imdb_id: 'tt1234567', puntaje: 5, titulo: 'Chernobyl' }.to_json)
      confirmacion = then_i_get_text(token, '¡Gracias! Registré tu calificación de Chernobyl: 5.')
      respuesta_al_boton = then_i_answer_the_button(token)

      BotClient.new(token).run_once

      expect([calificacion, confirmacion, respuesta_al_boton]).to all(have_been_requested)
    end
  end

  describe 'calificar serie' do
    before :each do
      stub_const('ENV', ENV.to_hash.merge('API_URL' => 'https://api.test'))
    end

    it 'pregunta por una serie con botones del 1 al 5 y marca la pendiente como preguntada' do
      token = 'fake_token'
      when_api_has_pending_ratings([{ id: 8, telegram_id: 141_733_544, imdb_id: 'tt5753856', titulo: 'Dark' }])
      pregunta = then_i_get_rating_question(token, '¿Qué te pareció Dark?', 'tt5753856')
      aviso = stub_request(:patch, 'https://api.test/calificaciones/pendientes/8')
              .with(body: { preguntada: true }.to_json)
              .to_return(status: 200)

      BotClient.new(token).preguntar_calificaciones_pendientes(Telegram::Bot::Client.new(token))

      expect(pregunta).to have_been_requested
      expect(aviso).to have_been_requested
    end

    it 'envía la calificación de una serie y confirma el puntaje elegido' do
      token = 'fake_token'
      when_i_tap_button(token, 'calificar:tt5753856:4', texto_pregunta: '¿Qué te pareció Dark?')
      calificacion = stub_request(:post, 'https://api.test/calificaciones')
                     .with(body: { telegram_id: 141_733_544, imdb_id: 'tt5753856', puntaje: 4 }.to_json)
                     .to_return(status: 201, body: { telegram_id: 141_733_544, imdb_id: 'tt5753856', puntaje: 4, titulo: 'Dark' }.to_json)
      confirmacion = then_i_get_text(token, '¡Gracias! Registré tu calificación de Dark: 4.')
      respuesta_al_boton = then_i_answer_the_button(token)

      BotClient.new(token).run_once

      expect([calificacion, confirmacion, respuesta_al_boton]).to all(have_been_requested)
    end
  end

  describe 'recomendación por género' do
    before :each do
      stub_const('ENV', ENV.to_hash.merge('API_URL' => 'https://api.test', 'GROQ_URL' => 'https://api.groq.com/openai/v1/chat/completions',
                                          'GROQ_API_KEY' => 'fake_groq_key', 'GROQ_MODEL' => 'modelo-de-prueba'))
    end

    it 'RG1: recomienda dos contenidos del género que se pide con otras palabras' do
      token = 'fake_token'
      when_groq_answers('recomendacion|Acción')
      recomendados = [{ imdb_id: 'tt0133093', titulo: 'Matrix', generos: ['Acción'] }, { imdb_id: 'tt0095016', titulo: 'Duro de Matar', generos: ['Acción'] }]
      stub_request(:get, 'https://api.test/recomendaciones').with(query: { telegram_id: '141733544', genero: 'Acción' }).to_return(status: 200, body: recomendados.to_json)

      when_i_send_text(token, 'recomendame una de acción')
      envio = then_i_get_keyboard(token, "Te recomiendo:\n1. Matrix (Acción)\n2. Duro de Matar (Acción)",
                                  [[['Agregar 1', 'lista:tt0133093'], ['Agregar 2', 'lista:tt0095016']], [['Agregar todas', 'lista:tt0133093,tt0095016']]])

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'RG4: avisa que ya vió todo lo del género' do
      token = 'fake_token'
      when_groq_answers('recomendacion|Acción')
      stub_request(:get, 'https://api.test/recomendaciones').with(query: { telegram_id: '141733544', genero: 'Acción' }).to_return(status: 200, body: [].to_json)

      when_i_send_text(token, 'recomendame una de acción')
      envio = then_i_get_text(token, 'Ya viste todo lo que tenemos de Acción.')

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'RG8: avisa que no hay contenido de un género no configurado' do
      token = 'fake_token'
      when_groq_answers('recomendacion|Comedia')
      stub_request(:get, 'https://api.test/recomendaciones').with(query: { telegram_id: '141733544', genero: 'Comedia' }).to_return(status: 400, body: { error: 'Uno o más géneros no están configurados en el sistema' }.to_json)

      when_i_send_text(token, 'recomendame una comedia')
      envio = then_i_get_text(token, 'No tenemos contenido del género Comedia.')

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'GR9: le pide el mail a una cuenta no registrada' do
      token = 'fake_token'
      when_groq_answers('recomendacion|Acción')
      stub_request(:get, 'https://api.test/recomendaciones').with(query: { telegram_id: '141733544', genero: 'Acción' }).to_return(status: 403, body: { error: 'La cuenta de Telegram no está registrada' }.to_json)

      when_i_send_text(token, 'recomendame una de acción')
      envio = then_i_get_text(token, 'Para usar el bot, primero necesito tu mail. ¿Me lo pasás?')

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'avisa que hubo un problema técnico si la API falla al pedir la recomendación' do
      token = 'fake_token'
      when_groq_answers('recomendacion|Acción')
      stub_request(:get, 'https://api.test/recomendaciones').with(query: { telegram_id: '141733544', genero: 'Acción' }).to_return(status: 500)

      when_i_send_text(token, 'recomendame una de acción')
      envio = then_i_get_text(token, 'Hubo un problema técnico, probá de nuevo más tarde.')

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end
  end

  describe 'recomendación cruzada' do
    before :each do
      stub_const('ENV', ENV.to_hash.merge('API_URL' => 'https://api.test', 'GROQ_URL' => 'https://api.groq.com/openai/v1/chat/completions',
                                          'GROQ_API_KEY' => 'fake_groq_key', 'GROQ_MODEL' => 'modelo-de-prueba'))
    end

    it 'muestra las recomendaciones cruzadas cuando el usuario no pide un género específico' do
      token = 'fake_token'
      when_i_send_text(token, 'recomendame algo')
      when_groq_answers('recomendacion')
      recomendados = [{ imdb_id: 'tt0120338', titulo: 'Titanic', generos: ['Romance'] }, { imdb_id: 'tt0172495', titulo: 'Gladiador', generos: ['Acción'] }]
      consulta = stub_request(:get, 'https://api.test/recomendaciones').with(query: { telegram_id: '141733544' }).to_return(status: 200, body: recomendados.to_json)
      envio = then_i_get_keyboard(token, "Te recomiendo:\n1. Titanic (Romance)\n2. Gladiador (Acción)",
                                  [[['Agregar 1', 'lista:tt0120338'], ['Agregar 2', 'lista:tt0172495']], [['Agregar todas', 'lista:tt0120338,tt0172495']]])

      BotClient.new(token).run_once

      expect([consulta, envio]).to all(have_been_requested)
    end

    it 'sugiere pedir novedades no hay recomendaciones cruzadas' do
      token = 'fake_token'
      when_groq_answers('recomendacion')
      stub_request(:get, 'https://api.test/recomendaciones').with(query: { telegram_id: '141733544' }).to_return(status: 200, body: [].to_json)

      when_i_send_text(token, 'recomendame algo')
      envio = then_i_get_text(token, 'Todavía no tengo una recomendación para vos. Si querés, preguntame por las novedades de la semana.')

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'le pide el mail a una cuenta no registrada que pide una recomendación cruzada' do
      token = 'fake_token'
      when_groq_answers('recomendacion')
      stub_request(:get, 'https://api.test/recomendaciones')
        .with(query: { telegram_id: '141733544' }).to_return(status: 403)

      when_i_send_text(token, 'recomendame algo')
      envio = then_i_get_text(token, 'Para usar el bot, primero necesito tu mail. ¿Me lo pasás?')

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'avisa si la API falla al pedir una recomendación cruzada' do
      token = 'fake_token'
      when_groq_answers('recomendacion')
      stub_request(:get, 'https://api.test/recomendaciones')
        .with(query: { telegram_id: '141733544' }).to_return(status: 500)

      when_i_send_text(token, 'recomendame algo')
      envio = then_i_get_text(token, 'Hubo un problema técnico, probá de nuevo más tarde.')

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end
  end

  describe 'información de un contenido' do
    before :each do
      stub_const('ENV', ENV.to_hash.merge('API_URL' => 'https://api.test', 'GROQ_URL' => 'https://api.groq.com/openai/v1/chat/completions',
                                          'GROQ_API_KEY' => 'fake_groq_key', 'GROQ_MODEL' => 'modelo-de-prueba'))
      when_groq_translates('A hacker discovers that the world he lives in is a simulation.', 'Un hacker descubre que el mundo en el que vive es una simulación.')
    end

    let(:informacion_de_matrix) do
      { titulo: 'The Matrix', anio: '1999', director: 'Lana Wachowski, Lilly Wachowski', actores: 'Keanu Reeves, Laurence Fishburne, Carrie-Anne Moss',
        sinopsis: 'A hacker discovers that the world he lives in is a simulation.', puntaje_imdb: '8.7' }
    end

    let(:mensaje_de_matrix) do
      "The Matrix (1999)\n" \
        "Dirección: Lana Wachowski, Lilly Wachowski\n" \
        "Actores: Keanu Reeves, Laurence Fishburne, Carrie-Anne Moss\n" \
        "Puntaje en IMDb: 8.7\n\n" \
        'Un hacker descubre que el mundo en el que vive es una simulación.'
    end

    it 'IC1: muestra la información de una película' do
      token = 'fake_token'
      when_groq_answers('informacion|Matrix')
      stub_request(:get, 'https://api.test/contenidos/informacion').with(query: { titulo: 'Matrix', telegram_id: '141733544' }).to_return(status: 200, body: informacion_de_matrix.to_json)

      when_i_send_text(token, '¿De qué se trata Matrix?')
      envio = then_i_get_text(token, mensaje_de_matrix)

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'IC10: le pide el mail a una cuenta no registrada' do
      token = 'fake_token'
      when_groq_answers('informacion|Matrix')
      stub_request(:get, 'https://api.test/contenidos/informacion').with(query: { titulo: 'Matrix', telegram_id: '141733544' })
                                                                   .to_return(status: 403, body: { error: 'La cuenta de Telegram no está registrada' }.to_json)

      when_i_send_text(token, '¿De qué se trata Matrix?')
      envio = then_i_get_text(token, 'Para usar el bot, primero necesito tu mail. ¿Me lo pasás?')

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'IC5: avisa que el contenido pedido no está en el catálogo' do
      token = 'fake_token'
      when_groq_answers('informacion|Gladiator')
      stub_request(:get, 'https://api.test/contenidos/informacion').with(query: { titulo: 'Gladiator', telegram_id: '141733544' })
                                                                   .to_return(status: 404, body: { error: 'El contenido no existe' }.to_json)

      when_i_send_text(token, '¿De qué se trata Gladiator?')
      envio = then_i_get_text(token, 'No tenemos "Gladiator" en el catálogo.')

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'avisa que hubo un problema técnico si la API falla al pedir información' do
      token = 'fake_token'
      when_groq_answers('informacion|Matrix')
      stub_request(:get, 'https://api.test/contenidos/informacion').with(query: { titulo: 'Matrix', telegram_id: '141733544' }).to_return(status: 503)

      when_i_send_text(token, '¿De qué se trata Matrix?')
      envio = then_i_get_text(token, 'Hubo un problema técnico, probá de nuevo más tarde.')

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'IC11: muestra el póster y la información de un contenido con póster' do
      token = 'fake_token'
      when_groq_answers('informacion|Matrix')
      stub_request(:get, 'https://api.test/contenidos/informacion').with(query: { titulo: 'Matrix', telegram_id: '141733544' })
                                                                   .to_return(status: 200, body: informacion_de_matrix.merge(poster: 'https://posters.test/matrix.jpg').to_json)

      when_i_send_text(token, '¿De qué se trata Matrix?')
      poster = then_i_get_photo(token, 'https://posters.test/matrix.jpg')
      envio = then_i_get_text(token, mensaje_de_matrix)

      BotClient.new(token).run_once

      expect([poster, envio]).to all(have_been_requested)
    end

    it 'IC12: muestra solo la información de un contenido sin póster' do
      token = 'fake_token'
      when_groq_answers('informacion|Matrix')
      stub_request(:get, 'https://api.test/contenidos/informacion').with(query: { titulo: 'Matrix', telegram_id: '141733544' })
                                                                   .to_return(status: 200, body: informacion_de_matrix.merge(poster: nil).to_json)

      when_i_send_text(token, '¿De qué se trata Matrix?')
      envio = then_i_get_text(token, mensaje_de_matrix)

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
      expect(a_request(:post, "https://api.telegram.org/bot#{token}/sendPhoto")).not_to have_been_made
    end

    it 'muestra la información aunque Telegram rechace el póster' do
      token = 'fake_token'
      when_groq_answers('informacion|Matrix')
      stub_request(:get, 'https://api.test/contenidos/informacion').with(query: { titulo: 'Matrix', telegram_id: '141733544' })
                                                                   .to_return(status: 200, body: informacion_de_matrix.merge(poster: 'https://posters.test/roto.jpg').to_json)

      when_i_send_text(token, '¿De qué se trata Matrix?')
      then_telegram_rejects_photo(token, 'https://posters.test/roto.jpg')
      envio = then_i_get_text(token, mensaje_de_matrix)

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'IC13: muestra la sinopsis traducida al español' do
      token = 'fake_token'
      when_groq_answers('informacion|Matrix')
      when_groq_translates('A hacker discovers that the world he lives in is a simulation.', 'Un hacker descubre que el mundo en el que vive es una simulación.')
      stub_request(:get, 'https://api.test/contenidos/informacion').with(query: { titulo: 'Matrix', telegram_id: '141733544' }).to_return(status: 200, body: informacion_de_matrix.to_json)

      when_i_send_text(token, '¿De qué se trata Matrix?')
      envio = then_i_get_text(token, mensaje_de_matrix.sub('A hacker discovers that the world he lives in is a simulation.', 'Un hacker descubre que el mundo en el que vive es una simulación.'))

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'IC14: muestra la sinopsis en inglés, como la tiene OMDb, si la traducción falla' do
      token = 'fake_token'
      when_groq_answers('informacion|Matrix')
      when_groq_fails_to_translate('A hacker discovers that the world he lives in is a simulation.')
      stub_request(:get, 'https://api.test/contenidos/informacion').with(query: { titulo: 'Matrix', telegram_id: '141733544' }).to_return(status: 200, body: informacion_de_matrix.to_json)

      when_i_send_text(token, '¿De qué se trata Matrix?')
      envio = then_i_get_text(token, mensaje_de_matrix.sub('Un hacker descubre que el mundo en el que vive es una simulación.', 'A hacker discovers that the world he lives in is a simulation.'))

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'IC6: avisa que no encontró información si OMDb no la tiene' do
      token = 'fake_token'
      when_groq_answers('informacion|Matrix')
      stub_request(:get, 'https://api.test/contenidos/informacion').with(query: { titulo: 'Matrix', telegram_id: '141733544' })
                                                                   .to_return(status: 404, body: { error: 'No hay información del contenido' }.to_json)

      when_i_send_text(token, '¿De qué se trata Matrix?')
      envio = then_i_get_text(token, 'No encontré información sobre "Matrix".')

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'IC8: ofrece elegir entre los contenidos que tienen el mismo título' do
      token = 'fake_token'
      when_groq_answers('informacion|Psicosis')
      opciones = [{ imdb_id: 'tt0054215', tipo: 'pelicula', titulo: 'Psicosis', anio: 1960 }, { imdb_id: 'tt0155975', tipo: 'pelicula', titulo: 'Psicosis', anio: 1998 }]
      stub_request(:get, 'https://api.test/contenidos/informacion').with(query: { titulo: 'Psicosis', telegram_id: '141733544' }).to_return(status: 300, body: opciones.to_json)

      when_i_send_text(token, '¿De qué se trata Psicosis?')
      envio = then_i_get_options(token, 'Encontré más de un contenido con ese título. ¿Cuál querés?',
                                 [['Película: Psicosis (1960)', 'info:tt0054215'], ['Película: Psicosis (1998)', 'info:tt0155975']])

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'IC9: muestra la información del contenido elegido con un botón' do
      token = 'fake_token'
      stub_request(:get, 'https://api.test/contenidos/tt0133093/informacion').with(query: { telegram_id: '141733544' }).to_return(status: 200, body: informacion_de_matrix.to_json)

      when_i_tap_button(token, 'info:tt0133093', texto_pregunta: 'Encontré más de un contenido con ese título. ¿Cuál querés?')
      envio = then_i_get_text(token, mensaje_de_matrix)
      respuesta_al_boton = then_i_answer_the_button(token)

      BotClient.new(token).run_once

      expect([envio, respuesta_al_boton]).to all(have_been_requested)
    end

    it 'avisa que hubo un problema técnico si la API falla al pedir el contenido elegido' do
      token = 'fake_token'
      stub_request(:get, 'https://api.test/contenidos/tt0133093/informacion').with(query: { telegram_id: '141733544' }).to_return(status: 503)

      when_i_tap_button(token, 'info:tt0133093', texto_pregunta: 'Encontré más de un contenido con ese título. ¿Cuál querés?')
      envio = then_i_get_text(token, 'Hubo un problema técnico, probá de nuevo más tarde.')
      respuesta_al_boton = then_i_answer_the_button(token)

      BotClient.new(token).run_once

      expect([envio, respuesta_al_boton]).to all(have_been_requested)
    end

    it 'avisa que no encontró información del contenido elegido si OMDb no la tiene' do
      token = 'fake_token'
      stub_request(:get, 'https://api.test/contenidos/tt0133093/informacion').with(query: { telegram_id: '141733544' })
                                                                             .to_return(status: 404, body: { error: 'No hay información del contenido' }.to_json)

      when_i_tap_button(token, 'info:tt0133093', texto_pregunta: 'Encontré más de un contenido con ese título. ¿Cuál querés?')
      envio = then_i_get_text(token, 'No encontré información sobre ese contenido.')
      respuesta_al_boton = then_i_answer_the_button(token)

      BotClient.new(token).run_once

      expect([envio, respuesta_al_boton]).to all(have_been_requested)
    end

    it 'muestra el tipo de cada opción cuando el título se repite entre contenidos de distinto tipo' do
      token = 'fake_token'
      when_groq_answers('informacion|Psicosis')
      opciones = [{ imdb_id: 'tt0054215', tipo: 'pelicula', titulo: 'Psicosis', anio: 1960 }, { imdb_id: 'tt5000001', tipo: 'serie', titulo: 'Psicosis', anio: 2017 },
                  { imdb_id: 'tt5000002', tipo: 'miniserie', titulo: 'Psicosis', anio: 2019 }]
      stub_request(:get, 'https://api.test/contenidos/informacion').with(query: { titulo: 'Psicosis', telegram_id: '141733544' }).to_return(status: 300, body: opciones.to_json)

      when_i_send_text(token, '¿De qué se trata Psicosis?')
      envio = then_i_get_options(token, 'Encontré más de un contenido con ese título. ¿Cuál querés?',
                                 [['Película: Psicosis (1960)', 'info:tt0054215'], ['Serie: Psicosis (2017)', 'info:tt5000001'], ['Miniserie: Psicosis (2019)', 'info:tt5000002']])

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end
  end

  describe 'lista para ver' do
    before :each do
      stub_const('ENV', ENV.to_hash.merge('API_URL' => 'https://api.test', 'GROQ_URL' => 'https://api.groq.com/openai/v1/chat/completions',
                                          'GROQ_API_KEY' => 'fake_groq_key', 'GROQ_MODEL' => 'modelo-de-prueba'))
    end

    it 'LV8: muestra los contenidos de la lista para ver' do
      token = 'fake_token'
      when_groq_answers('ver_lista')
      lista = [{ imdb_id: 'tt0133093', tipo: 'pelicula', titulo: 'Matrix', anio: 1999 }, { imdb_id: 'tt5753856', tipo: 'serie', titulo: 'Dark', anio: 2017 }]
      stub_request(:get, 'https://api.test/lista-para-ver').with(query: { telegram_id: '141733544' }).to_return(status: 200, body: lista.to_json)

      when_i_send_text(token, 'mostrame mi lista')
      envio = then_i_get_text(token, "Tu lista para ver:\n1. Película: Matrix (1999)\n2. Serie: Dark (2017)")

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'LV9: avisa que la lista para ver está vacía' do
      token = 'fake_token'
      when_groq_answers('ver_lista')
      stub_request(:get, 'https://api.test/lista-para-ver').with(query: { telegram_id: '141733544' }).to_return(status: 200, body: '[]')

      when_i_send_text(token, 'mostrame mi lista')
      envio = then_i_get_text(token, 'Tu lista para ver está vacía.')

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'LV11: le pide el mail a una cuenta no registrada que pide su lista para ver' do
      token = 'fake_token'
      when_groq_answers('ver_lista')
      stub_request(:get, 'https://api.test/lista-para-ver').with(query: { telegram_id: '141733544' }).to_return(status: 403)

      when_i_send_text(token, 'mostrame mi lista')
      envio = then_i_get_text(token, 'Para usar el bot, primero necesito tu mail. ¿Me lo pasás?')

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'avisa que hubo un problema técnico si la API falla al pedir la lista para ver' do
      token = 'fake_token'
      when_groq_answers('ver_lista')
      stub_request(:get, 'https://api.test/lista-para-ver').with(query: { telegram_id: '141733544' }).to_return(status: 500)

      when_i_send_text(token, 'mostrame mi lista')
      envio = then_i_get_text(token, 'Hubo un problema técnico, probá de nuevo más tarde.')

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'LV3: agrega a la lista para ver el contenido que nombra el usuario' do
      token = 'fake_token'
      when_groq_answers('agregar_a_lista|Dark')
      respuesta = { agregados: [{ imdb_id: 'tt5753856', tipo: 'serie', titulo: 'Dark', anio: 2017 }], ya_en_la_lista: [] }
      stub_request(:post, 'https://api.test/lista-para-ver').with(body: { telegram_id: 141_733_544, titulo: 'Dark' }.to_json).to_return(status: 201, body: respuesta.to_json)

      when_i_send_text(token, 'agregá Dark a mi lista')
      envio = then_i_get_text(token, 'Agregué Dark a tu lista para ver.')

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'LV7: avisa que el contenido ya está en la lista para ver' do
      token = 'fake_token'
      when_groq_answers('agregar_a_lista|Dark')
      stub_request(:post, 'https://api.test/lista-para-ver').to_return(status: 409, body: { error: 'El contenido ya está en la lista para ver' }.to_json)

      when_i_send_text(token, 'agregá Dark a mi lista')
      envio = then_i_get_text(token, 'Dark ya está en tu lista para ver.')

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'LV6: avisa que el título que se pide agregar a la lista no está en el catálogo' do
      token = 'fake_token'
      when_groq_answers('agregar_a_lista|Gladiator')
      stub_request(:post, 'https://api.test/lista-para-ver').to_return(status: 404, body: { error: 'El contenido no existe' }.to_json)

      when_i_send_text(token, 'agregá Gladiator a mi lista')
      envio = then_i_get_text(token, 'No tenemos "Gladiator" en el catálogo.')

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'LV4: ofrece elegir entre los contenidos que tienen el título que se pide agregar a la lista' do
      token = 'fake_token'
      when_groq_answers('agregar_a_lista|Psicosis')
      opciones = [{ imdb_id: 'tt0054215', tipo: 'pelicula', titulo: 'Psicosis', anio: 1960 }, { imdb_id: 'tt0155975', tipo: 'pelicula', titulo: 'Psicosis', anio: 1998 }]
      stub_request(:post, 'https://api.test/lista-para-ver').to_return(status: 300, body: opciones.to_json)

      when_i_send_text(token, 'agregá Psicosis a mi lista')
      envio = then_i_get_options(token, 'Encontré más de un contenido con ese título. ¿Cuál querés?',
                                 [['Película: Psicosis (1960)', 'lista:tt0054215'], ['Película: Psicosis (1998)', 'lista:tt0155975']])

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'le pide el mail a una cuenta no registrada que pide agregar un título a la lista para ver' do
      token = 'fake_token'
      when_groq_answers('agregar_a_lista|Dark')
      stub_request(:post, 'https://api.test/lista-para-ver').to_return(status: 403, body: { error: 'La cuenta de Telegram no está registrada' }.to_json)

      when_i_send_text(token, 'agregá Dark a mi lista')
      envio = then_i_get_text(token, 'Para usar el bot, primero necesito tu mail. ¿Me lo pasás?')

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'avisa que hubo un problema técnico si la API falla al pedir agregar un título a la lista para ver' do
      token = 'fake_token'
      when_groq_answers('agregar_a_lista|Dark')
      stub_request(:post, 'https://api.test/lista-para-ver').to_return(status: 500)

      when_i_send_text(token, 'agregá Dark a mi lista')
      envio = then_i_get_text(token, 'Hubo un problema técnico, probá de nuevo más tarde.')

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'LV5: agrega a la lista para ver el contenido elegido con un botón' do
      token = 'fake_token'
      respuesta = { agregados: [{ imdb_id: 'tt0054215', tipo: 'pelicula', titulo: 'Psicosis', anio: 1960 }], ya_en_la_lista: [] }
      stub_request(:post, 'https://api.test/lista-para-ver').with(body: { telegram_id: 141_733_544, imdb_ids: ['tt0054215'] }.to_json).to_return(status: 201, body: respuesta.to_json)

      when_i_tap_button(token, 'lista:tt0054215', texto_pregunta: 'Encontré más de un contenido con ese título. ¿Cuál querés?')
      envio = then_i_get_text(token, 'Agregué Psicosis a tu lista para ver.')
      respuesta_al_boton = then_i_answer_the_button(token)

      BotClient.new(token).run_once

      expect([envio, respuesta_al_boton]).to all(have_been_requested)
    end

    it 'LV2: agrega a la lista para ver todos los contenidos recomendados con un botón' do
      token = 'fake_token'
      agregados = [{ imdb_id: 'tt0133093', tipo: 'pelicula', titulo: 'Matrix', anio: 1999 }, { imdb_id: 'tt0095016', tipo: 'pelicula', titulo: 'Duro de Matar', anio: 1988 }]
      pedido = { telegram_id: 141_733_544, imdb_ids: %w[tt0133093 tt0095016] }
      stub_request(:post, 'https://api.test/lista-para-ver').with(body: pedido.to_json).to_return(status: 201, body: { agregados:, ya_en_la_lista: [] }.to_json)

      when_i_tap_button(token, 'lista:tt0133093,tt0095016', texto_pregunta: "Te recomiendo:\n1. Matrix (Acción)\n2. Duro de Matar (Acción)")
      envio = then_i_get_text(token, 'Agregué Matrix y Duro de Matar a tu lista para ver.')
      respuesta_al_boton = then_i_answer_the_button(token)

      BotClient.new(token).run_once

      expect([envio, respuesta_al_boton]).to all(have_been_requested)
    end

    it 'LV12: avisa cuáles ya estaban en la lista para ver al agregar todos los recomendados' do
      token = 'fake_token'
      respuesta = { agregados: [{ imdb_id: 'tt0095016', tipo: 'pelicula', titulo: 'Duro de Matar', anio: 1988 }],
                    ya_en_la_lista: [{ imdb_id: 'tt0133093', tipo: 'pelicula', titulo: 'Matrix', anio: 1999 }] }
      stub_request(:post, 'https://api.test/lista-para-ver').to_return(status: 201, body: respuesta.to_json)

      when_i_tap_button(token, 'lista:tt0133093,tt0095016', texto_pregunta: "Te recomiendo:\n1. Matrix (Acción)\n2. Duro de Matar (Acción)")
      envio = then_i_get_text(token, 'Agregué Duro de Matar a tu lista para ver. Matrix ya estaba.')
      respuesta_al_boton = then_i_answer_the_button(token)

      BotClient.new(token).run_once

      expect([envio, respuesta_al_boton]).to all(have_been_requested)
    end

    it 'avisa que el contenido elegido con un botón ya está en la lista para ver' do
      token = 'fake_token'
      stub_request(:post, 'https://api.test/lista-para-ver').to_return(status: 409, body: { error: 'El contenido ya está en la lista para ver' }.to_json)

      when_i_tap_button(token, 'lista:tt0133093', texto_pregunta: "Te recomiendo:\n1. Matrix (Acción)\n2. Duro de Matar (Acción)")
      envio = then_i_get_text(token, 'Ese contenido ya está en tu lista para ver.')
      respuesta_al_boton = then_i_answer_the_button(token)

      BotClient.new(token).run_once

      expect([envio, respuesta_al_boton]).to all(have_been_requested)
    end

    it 'avisa que hubo un problema técnico si la API falla al agregar a la lista para ver con un botón' do
      token = 'fake_token'
      stub_request(:post, 'https://api.test/lista-para-ver').to_return(status: 500)

      when_i_tap_button(token, 'lista:tt0133093', texto_pregunta: "Te recomiendo:\n1. Matrix (Acción)\n2. Duro de Matar (Acción)")
      envio = then_i_get_text(token, 'Hubo un problema técnico, probá de nuevo más tarde.')
      respuesta_al_boton = then_i_answer_the_button(token)

      BotClient.new(token).run_once

      expect([envio, respuesta_al_boton]).to all(have_been_requested)
    end
  end
end
