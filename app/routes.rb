require "#{File.dirname(__FILE__)}/../lib/routing"
require "#{File.dirname(__FILE__)}/../lib/version"
require_relative 'conector_api'
require_relative 'clasificador_groq'
require_relative 'fiu_flix'

class Routes
  include Routing

  MENSAJE_ERROR_TECNICO = 'Hubo un problema técnico, probá de nuevo más tarde.'.freeze
  MENSAJE_BIENVENIDA = '¡Hola! Soy el bot de FiuFlix 🎬 Para empezar, pasame el mail con el que estás registrado en Netflix.'.freeze

  def self.saludar(bot, message, texto_para_registrado)
    fiu_flix = FiuFlix.new(ConectorApi.new(ENV.fetch('API_URL')))
    texto = fiu_flix.necesita_mail?(message.chat.id) ? MENSAJE_BIENVENIDA : texto_para_registrado
    bot.api.send_message(chat_id: message.chat.id, text: texto)
  rescue ErrorDeApi
    bot.api.send_message(chat_id: message.chat.id, text: MENSAJE_ERROR_TECNICO)
  end

  on_message '/start' do |bot, message|
    saludar(bot, message, "Hola, #{message.from.first_name}")
  end

  on_message '/version' do |bot, message|
    bot.api.send_message(chat_id: message.chat.id, text: Version.current)
  end

  default do |bot, message|
    clasificador = ClasificadorGroq.new(api_key: ENV.fetch('GROQ_API_KEY'), modelo: ENV.fetch('GROQ_MODEL'))
    fiu_flix = FiuFlix.new(ConectorApi.new(ENV.fetch('API_URL')), clasificador:)
    if message.text && fiu_flix.interpretar(message.text) == :novedades_semanales
      novedades = fiu_flix.novedades_semanales(message.chat.id)
      texto = if novedades.empty?
                'No hay novedades esta semana.'
              else
                lineas = novedades.map { |novedad| "- #{novedad['titulo']} (#{novedad['generos'].join(', ')})" }
                "Novedades de la semana:\n#{lineas.join("\n")}"
              end
      bot.api.send_message(chat_id: message.chat.id, text: texto)
    else
      saludar(bot, message, 'Uh? No te entiendo! Me repetis la pregunta?')
    end
  rescue UsuarioNoRegistradoError
    bot.api.send_message(chat_id: message.chat.id, text: 'Para usar el bot, primero necesito tu mail. ¿Me lo pasás?')
  end

  on_message_pattern(/\A(?<email>.*@.*)\z/) do |bot, message, args|
    fiu_flix = FiuFlix.new(ConectorApi.new(ENV.fetch('API_URL')))
    texto = if fiu_flix.registrar(message.chat.id, args['email'])
              "¡Listo! Quedaste registrado con #{args['email']}."
            else
              MENSAJE_ERROR_TECNICO
            end

    bot.api.send_message(chat_id: message.chat.id, text: texto)
  rescue CuentaYaRegistradaError
    bot.api.send_message(chat_id: message.chat.id, text: 'Esta cuenta de Telegram ya está registrada.')
  rescue MailInvalidoError
    bot.api.send_message(chat_id: message.chat.id, text: 'Ese mail no es válido. Revisalo y mandámelo de nuevo.')
  rescue MailYaRegistradoError
    bot.api.send_message(chat_id: message.chat.id, text: 'Ese mail ya está registrado con otra cuenta de Telegram.')
  end

  on_message_pattern(/\Ahola\b/i) do |bot, message, _args|
    saludar(bot, message, "Hola, #{message.from.first_name}")
  end

  on_message 'novedades' do |bot, message|
    fiu_flix = FiuFlix.new(ConectorApi.new(ENV.fetch('API_URL')))
    novedades = fiu_flix.novedades_semanales(message.chat.id)
    texto = if novedades.empty?
              'No hay novedades esta semana.'
            else
              lineas = novedades.map { |novedad| "- #{novedad['titulo']} (#{novedad['generos'].join(', ')})" }
              "Novedades de la semana:\n#{lineas.join("\n")}"
            end

    bot.api.send_message(chat_id: message.chat.id, text: texto)
  rescue UsuarioNoRegistradoError
    bot.api.send_message(chat_id: message.chat.id, text: 'Para usar el bot, primero necesito tu mail. ¿Me lo pasás?')
  end
end
