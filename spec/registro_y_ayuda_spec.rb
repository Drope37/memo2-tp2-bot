require 'spec_helper'
require_relative 'helpers/bot_client_helpers'

describe 'BotClient' do
  include_context 'with simulated bot services'

  let(:pedidos_esperados) do
    <<~TEXTO.chomp
      • Las novedades de la semana: "¿qué hay de nuevo?"
      • Una recomendación de un género: "recomendame una de acción"
      • Una recomendación sin género: "recomendame algo"
      • Información de un contenido: "¿de qué se trata Gladiador?"
      • Ver tu lista para ver: "mostrame mi lista"
      • Agregar un contenido a tu lista: "agregá Dark a mi lista"
      • Sacar un contenido de tu lista: "sacá Dark de mi lista"

      Y cuando Netflix me avise que terminaste algo, te pregunto qué te pareció.
    TEXTO
  end

  describe 'registro' do
    it 'pide el mail a una cuenta nueva que inicia la conversación' do
      user_url = 'https://api.test/usuarios?telegram_id=141733544'

      stub_request(:get, user_url).to_return(status: 200, body: '[]')

      when_i_send_text(token, 'hola')
      envio = then_i_get_text(token, '¡Hola! Soy el bot de FiuFlix 🎬 Para empezar, pasame el mail con el que estás registrado en Netflix.')

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'pide el mail a una cuenta nueva que manda /start' do
      stub_request(:get, 'https://api.test/usuarios?telegram_id=141733544').to_return(status: 200, body: '[]')

      when_i_send_text(token, '/start')
      envio = then_i_get_text(token, Mensajes::MENSAJE_BIENVENIDA)

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'AY2: saluda por su nombre y muestra la ayuda cuando recibe /start' do
      stub_request(:get, 'https://api.test/usuarios?telegram_id=141733544')
        .to_return(status: 200, body: [{ telegram_id: 141_733_544, email: 'juan@mail.com' }].to_json)

      when_i_send_text(token, '/start')
      envio = then_i_get_text(token, "¡Hola, Emilio!\n\nPodés pedirme:\n#{pedidos_esperados}")

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'pide el mail a una cuenta nueva que saluda con otras palabras' do
      stub_request(:get, 'https://api.test/usuarios?telegram_id=141733544').to_return(status: 200, body: '[]')

      when_i_send_text(token, 'Hola, quiero usar FiuFlix')
      envio = then_i_get_text(token, Mensajes::MENSAJE_BIENVENIDA)

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'AY3: saluda por su nombre y muestra la ayuda cuando recibe un saludo' do
      stub_request(:get, 'https://api.test/usuarios?telegram_id=141733544')
        .to_return(status: 200, body: [{ telegram_id: 141_733_544, email: 'juan@mail.com' }].to_json)

      when_i_send_text(token, 'Hola')
      envio = then_i_get_text(token, "¡Hola, Emilio!\n\nPodés pedirme:\n#{pedidos_esperados}")

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'pide el mail a una cuenta nueva que manda cualquier otra cosa' do
      stub_request(:get, 'https://api.test/usuarios?telegram_id=141733544').to_return(status: 200, body: '[]')

      when_groq_answers('otra')
      when_i_send_text(token, 'quiero ver algo')
      envio = then_i_get_text(token, Mensajes::MENSAJE_BIENVENIDA)

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'pide el mail a una cuenta nueva que manda algo que no es texto' do
      stub_request(:get, 'https://api.test/usuarios?telegram_id=141733544').to_return(status: 200, body: '[]')

      when_i_send_sticker(token)
      envio = then_i_get_text(token, Mensajes::MENSAJE_BIENVENIDA)

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'RU1: registra la cuenta con el mail que manda el usuario' do
      stub_request(:post, 'https://api.test/usuarios')
        .with(body: { telegram_id: 141_733_544, email: 'juan@mail.com' }.to_json)
        .to_return(status: 201, body: { id: 1, telegram_id: 141_733_544, email: 'juan@mail.com' }.to_json)

      when_i_send_text(token, 'juan@mail.com')
      envio = then_i_get_text(token, '¡Listo! Quedaste registrado con juan@mail.com.')

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'RU2: avisa que la cuenta ya está registrada si manda otro mail' do
      stub_request(:post, 'https://api.test/usuarios')
        .with(body: { telegram_id: 141_733_544, email: 'otro@mail.com' }.to_json)
        .to_return(status: 409, body: { error: 'La cuenta de Telegram ya está registrada' }.to_json)

      when_i_send_text(token, 'otro@mail.com')
      envio = then_i_get_text(token, 'Esta cuenta de Telegram ya está registrada.')

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'avisa que hubo un problema técnico si la API falla al consultar la cuenta' do
      stub_request(:get, 'https://api.test/usuarios?telegram_id=141733544').to_return(status: 500)

      when_i_send_text(token, 'hola')
      envio = then_i_get_text(token, 'Hubo un problema técnico, probá de nuevo más tarde.')

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'avisa que hubo un problema técnico si la API falla al registrar la cuenta' do
      stub_request(:post, 'https://api.test/usuarios').to_return(status: 500)

      when_i_send_text(token, 'juan@mail.com')
      envio = then_i_get_text(token, 'Hubo un problema técnico, probá de nuevo más tarde.')

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'VR6: avisa que el mail no es válido' do
      stub_request(:post, 'https://api.test/usuarios').to_return(status: 400, body: { error: 'El mail no tiene un formato válido' }.to_json)

      when_i_send_text(token, 'juan @mail.com')
      envio = then_i_get_text(token, 'Ese mail no es válido. Revisalo y mandámelo de nuevo.')

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'VR9: avisa que el mail ya está registrado con otra cuenta de Telegram' do
      stub_request(:post, 'https://api.test/usuarios').to_return(status: 409, body: { error: 'El mail ya está registrado' }.to_json)

      when_i_send_text(token, 'juan@mail.com')
      envio = then_i_get_text(token, 'Ese mail ya está registrado con otra cuenta de Telegram.')

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end
  end

  describe 'lenguaje natural' do
    it 'AY1 (LN2): avisa que no puede ayudar y muestra qué se le puede pedir' do
      when_groq_answers('otra')
      stub_request(:get, 'https://api.test/usuarios?telegram_id=141733544')
        .to_return(status: 200, body: [{ telegram_id: 141_733_544, email: 'juan@mail.com' }].to_json)

      when_i_send_text(token, '¿va a llover hoy?')
      envio = then_i_get_text(token, "No puedo ayudarte con eso, pero podés pedirme:\n#{pedidos_esperados}")

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'da la bienvenida a una cuenta no registrada que quiere registrarse con otras palabras' do
      stub_request(:get, 'https://api.test/usuarios?telegram_id=141733544').to_return(status: 200, body: '[]')

      when_i_send_text(token, 'Hola, me quiero registrar')
      envio = then_i_get_text(token, '¡Hola! Soy el bot de FiuFlix 🎬 Para empezar, pasame el mail con el que estás registrado en Netflix.')

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'AY4: le pide el mail a una cuenta no registrada ante un pedido desconocido' do
      when_groq_answers('otra')
      stub_request(:get, 'https://api.test/usuarios?telegram_id=141733544').to_return(status: 200, body: '[]')

      when_i_send_text(token, '¿va a llover hoy?')
      envio = then_i_get_text(token, '¡Hola! Soy el bot de FiuFlix 🎬 Para empezar, pasame el mail con el que estás registrado en Netflix.')

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end
  end
end
