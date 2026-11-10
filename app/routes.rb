require "#{File.dirname(__FILE__)}/../lib/routing"
require "#{File.dirname(__FILE__)}/../lib/version"
require "#{File.dirname(__FILE__)}/tv/series"
require_relative 'conector_api'
require_relative 'fiu_flix'

class Routes
  include Routing

  MENSAJE_ERROR_TECNICO = 'Hubo un problema técnico, probá de nuevo más tarde.'.freeze

  on_message '/start' do |bot, message|
    bot.api.send_message(chat_id: message.chat.id, text: "Hola, #{message.from.first_name}")
  end

  on_message_pattern %r{/say_hi (?<name>.*)} do |bot, message, args|
    bot.api.send_message(chat_id: message.chat.id, text: "Hola, #{args['name']}")
  end

  on_message '/stop' do |bot, message|
    bot.api.send_message(chat_id: message.chat.id, text: "Chau, #{message.from.username}")
  end

  on_message '/time' do |bot, message|
    bot.api.send_message(chat_id: message.chat.id, text: "La hora es, #{Time.now}")
  end

  on_message '/tv' do |bot, message|
    kb = [Tv::Series.all.map do |tv_serie|
      Telegram::Bot::Types::InlineKeyboardButton.new(text: tv_serie.name, callback_data: tv_serie.id.to_s)
    end]
    markup = Telegram::Bot::Types::InlineKeyboardMarkup.new(inline_keyboard: kb)

    bot.api.send_message(chat_id: message.chat.id, text: 'Quien se queda con el trono?', reply_markup: markup)
  end

  on_message '/busqueda_centro' do |bot, message|
    kb = [[
      Telegram::Bot::Types::KeyboardButton.new(text: 'Compartime tu ubicacion', request_location: true)
    ]]
    markup = Telegram::Bot::Types::ReplyKeyboardMarkup.new(keyboard: kb)
    bot.api.send_message(chat_id: message.chat.id, text: 'Busqueda por ubicacion', reply_markup: markup)
  end

  on_location_response do |bot, message|
    response = "Ubicacion es Lat:#{message.location.latitude} - Long:#{message.location.longitude}"
    puts response
    bot.api.send_message(chat_id: message.chat.id, text: response)
  end

  on_response_to 'Quien se queda con el trono?' do |bot, message|
    response = Tv::Series.handle_response message.data
    bot.api.send_message(chat_id: message.message.chat.id, text: response)
  end

  on_message '/version' do |bot, message|
    bot.api.send_message(chat_id: message.chat.id, text: Version.current)
  end

  default do |bot, message|
    bot.api.send_message(chat_id: message.chat.id, text: 'Uh? No te entiendo! Me repetis la pregunta?')
  end

  on_message_pattern(/\A(?<email>\S+@\S+)\z/) do |bot, message, args|
    fiu_flix = FiuFlix.new(ConectorApi.new(ENV.fetch('API_URL')))
    texto = if fiu_flix.registrar(message.chat.id, args['email'])
              "¡Listo! Quedaste registrado con #{args['email']}."
            else
              MENSAJE_ERROR_TECNICO
            end

    bot.api.send_message(chat_id: message.chat.id, text: texto)
  rescue CuentaYaRegistradaError
    bot.api.send_message(chat_id: message.chat.id, text: 'Esta cuenta de Telegram ya está registrada.')
  end

  on_message 'hola' do |bot, message|
    fiu_flix = FiuFlix.new(ConectorApi.new(ENV.fetch('API_URL')))
    texto = if fiu_flix.necesita_mail?(message.chat.id)
              '¡Hola! Soy el bot de FiuFlix 🎬 Para empezar, pasame el mail con el que estás registrado en Netflix.'
            else
              "Hola, #{message.from.first_name}"
            end

    bot.api.send_message(chat_id: message.chat.id, text: texto)
  rescue ErrorDeApi
    bot.api.send_message(chat_id: message.chat.id, text: MENSAJE_ERROR_TECNICO)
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
  end
end
