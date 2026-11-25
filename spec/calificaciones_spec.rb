require 'spec_helper'
require_relative 'helpers/bot_client_helpers'

describe 'BotClient' do
  include_context 'with simulated bot services'

  describe 'calificar película' do
    it 'pregunta qué le pareció una película pendiente, con botones del 1 al 5, y avisa a la API que ya preguntó' do
      when_api_has_pending_ratings([{ id: 1, telegram_id: 141_733_544, imdb_id: 'tt0133093', titulo: 'Matrix' }])
      aviso = stub_request(:patch, 'https://api.test/calificaciones/pendientes/1')
              .with(body: { preguntada: true }.to_json)
              .to_return(status: 200, body: { id: 1, telegram_id: 141_733_544, imdb_id: 'tt0133093', titulo: 'Matrix' }.to_json)
      envio = then_i_get_rating_question(token, '¿Qué te pareció Matrix?', 'tt0133093')

      BotClient.new(token).preguntar_calificaciones_pendientes(Telegram::Bot::Client.new(token))

      expect(envio).to have_been_requested
      expect(aviso).to have_been_requested
    end

    it 'sigue con la siguiente pendiente si Telegram rechaza la pregunta de una' do
      when_api_has_pending_ratings([{ id: 1, telegram_id: 141_733_544, imdb_id: 'tt0133093', titulo: 'Matrix' },
                                    { id: 2, telegram_id: 141_733_544, imdb_id: 'tt0120338', titulo: 'Titanic' }])
      then_telegram_rejects_message(token, '¿Qué te pareció Matrix?')
      then_i_get_rating_question(token, '¿Qué te pareció Titanic?', 'tt0120338')
      aviso_de_matrix = stub_request(:patch, 'https://api.test/calificaciones/pendientes/1')
      aviso_de_titanic = stub_request(:patch, 'https://api.test/calificaciones/pendientes/2')
                         .to_return(status: 200, body: { id: 2, telegram_id: 141_733_544, imdb_id: 'tt0120338', titulo: 'Titanic' }.to_json)

      BotClient.new(token).preguntar_calificaciones_pendientes(Telegram::Bot::Client.new(token))

      expect(aviso_de_titanic).to have_been_requested
      expect(aviso_de_matrix).not_to have_been_requested
    end

    it 'no se cae si la API no da las calificaciones pendientes' do
      stub_request(:get, 'https://api.test/calificaciones/pendientes').to_return(status: 500)

      expect { BotClient.new(token).preguntar_calificaciones_pendientes(Telegram::Bot::Client.new(token)) }.not_to raise_error
    end

    it 'registra la calificación que elige el usuario con un botón y se la confirma' do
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
      when_i_tap_button(token, 'calificar:tt0133093:4')
      stub_request(:post, 'https://api.test/calificaciones').to_return(status: 500)
      envio = then_i_get_text(token, 'Hubo un problema técnico, probá de nuevo más tarde.')
      respuesta_al_boton = then_i_answer_the_button(token)

      BotClient.new(token).run_once

      expect([envio, respuesta_al_boton]).to all(have_been_requested)
    end

    it 'no se cae si la API no responde al pedir las calificaciones pendientes' do
      stub_request(:get, 'https://api.test/calificaciones/pendientes').to_raise(Faraday::ConnectionFailed.new('API caída'))

      expect { BotClient.new(token).preguntar_calificaciones_pendientes(Telegram::Bot::Client.new(token)) }.not_to raise_error
    end

    it 'avisa que ya calificó la película si vuelve a tocar un botón' do
      when_i_tap_button(token, 'calificar:tt0133093:2')
      stub_request(:post, 'https://api.test/calificaciones').to_return(status: 409, body: { error: 'El contenido ya fue calificado' }.to_json)
      envio = then_i_get_text(token, 'Ya calificaste Matrix.')
      respuesta_al_boton = then_i_answer_the_button(token)

      BotClient.new(token).run_once

      expect([envio, respuesta_al_boton]).to all(have_been_requested)
    end
  end

  describe 'calificar miniserie' do
    it 'pregunta por una miniserie con botones del 1 al 5 y marca la pendiente como preguntada' do
      when_api_has_pending_ratings([{ id: 7, telegram_id: 141_733_544, imdb_id: 'tt1234567', titulo: 'Chernobyl' }])
      pregunta = then_i_get_rating_question(token, '¿Qué te pareció Chernobyl?', 'tt1234567')
      aviso = stub_request(:patch, 'https://api.test/calificaciones/pendientes/7')
              .with(body: { preguntada: true }.to_json)
              .to_return(status: 200, body: { id: 7, telegram_id: 141_733_544, imdb_id: 'tt1234567', titulo: 'Chernobyl' }.to_json)

      BotClient.new(token).preguntar_calificaciones_pendientes(Telegram::Bot::Client.new(token))

      expect(pregunta).to have_been_requested
      expect(aviso).to have_been_requested
    end

    it 'registra la calificación de la miniserie y se la confirma al usuario' do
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
    it 'pregunta por una serie con botones del 1 al 5 y marca la pendiente como preguntada' do
      when_api_has_pending_ratings([{ id: 8, telegram_id: 141_733_544, imdb_id: 'tt5753856', titulo: 'Dark' }])
      pregunta = then_i_get_rating_question(token, '¿Qué te pareció Dark?', 'tt5753856')
      aviso = stub_request(:patch, 'https://api.test/calificaciones/pendientes/8')
              .with(body: { preguntada: true }.to_json)
              .to_return(status: 200, body: { id: 8, telegram_id: 141_733_544, imdb_id: 'tt5753856', titulo: 'Dark' }.to_json)

      BotClient.new(token).preguntar_calificaciones_pendientes(Telegram::Bot::Client.new(token))

      expect(pregunta).to have_been_requested
      expect(aviso).to have_been_requested
    end

    it 'envía la calificación de una serie y confirma el puntaje elegido' do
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
end
