require_relative '../web_mock'
require_relative '../../app/bot_client'

module BotClientHelpers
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
    botones = (1..5).map { |puntaje| [puntaje.to_s, "calificar:#{imdb_id}:#{puntaje}"] }
    then_i_get_keyboard(token, message_text, [botones])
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
    then_i_get_keyboard(token, message_text, botones.map { |boton| [boton] })
  end

  def then_i_get_keyboard(token, message_text, filas)
    teclado = filas.map { |fila| fila.map { |texto, dato| { text: texto, callback_data: dato } } }
    body = { ok: true, result: { message_id: 12, date: 1_557_782_999, chat: { id: 141_733_544, type: 'private' }, text: message_text } }

    stub_request(:post, "https://api.telegram.org/bot#{token}/sendMessage")
      .with(body: { 'chat_id' => '141733544', 'text' => message_text, 'reply_markup' => { inline_keyboard: teclado }.to_json })
      .to_return(status: 200, body: body.to_json, headers: {})
  end
end

RSpec.shared_context 'with simulated bot services' do
  include BotClientHelpers

  let(:token) { 'fake_token' }

  before :each do
    configuration = {
      'API_URL' => 'https://api.test',
      'GROQ_URL' => 'https://api.groq.com/openai/v1/chat/completions',
      'GROQ_API_KEY' => 'fake_groq_key',
      'GROQ_MODEL' => 'modelo-de-prueba'
    }
    stub_const('ENV', ENV.to_h.merge(configuration))
  end
end
