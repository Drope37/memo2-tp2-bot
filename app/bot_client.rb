require 'telegram/bot'
require "#{File.dirname(__FILE__)}/../app/routes"
require 'semantic_logger'
require 'securerandom'

class BotClient
  MENSAJES_QUE_SE_ATIENDEN = [Telegram::Bot::Types::Message, Telegram::Bot::Types::CallbackQuery].freeze

  def initialize(token = ENV['TELEGRAM_TOKEN'], log_level = ENV['LOG_LEVEL'] || 'error', log_url = ENV['LOG_URL'])
    @token = token
    @username = ENV['TELEGRAM_USERNAME']
    SemanticLogger.default_level = log_level.to_sym
    SemanticLogger.add_appender(
      io: $stdout
    )
    unless log_url.nil? || log_url.empty?
      SemanticLogger.add_appender(
        appender: :http,
        url: log_url,
        application: 'bot',
        header: {
          'Authorization' => "Bearer #{ENV['LOG_TOKEN']}",
          'Content-Type' => 'application/x-ndjson'
        }
      )
    end
    @logger = SemanticLogger['BotClient']
  end

  def start
    @logger.info "Starting bot version:#{Version.current}"
    @logger.info "username is #{@username}"
    run_client do |bot|
      loop { atender_una_vuelta(bot) }
    rescue StandardError => e
      @logger.fatal e.message
    end
  end

  def run_once
    run_client do |bot|
      bot.fetch_updates { |message| handle_message(message, bot) }
    end
  end

  def atender_una_vuelta(bot)
    bot.fetch_updates { |message| handle_message(message, bot) }
    preguntar_calificaciones_pendientes(bot)
  end

  def preguntar_calificaciones_pendientes(bot)
    Thread.current[:cid] = "cid:pendientes-#{SecureRandom.uuid}"
    SemanticLogger.tagged(Thread.current[:cid]) do
      fiu_flix = FiuFlix.new(ConectorApi.new(ENV.fetch('API_URL')))
      fiu_flix.preguntar_calificaciones_pendientes { |pendiente| preguntar_calificacion(bot, pendiente) }
    rescue StandardError => e
      @logger.error "No se pudieron preguntar las calificaciones pendientes: #{e.message}"
    end
  end

  private

  def preguntar_calificacion(bot, pendiente)
    teclado = Mensajes.teclado_de_calificacion(pendiente['imdb_id'])
    bot.api.send_message(chat_id: pendiente['telegram_id'], text: Mensajes.pregunta_de_calificacion(pendiente['titulo']), reply_markup: teclado)
  rescue Telegram::Bot::Exceptions::ResponseError => e
    @logger.error("No se pudo preguntar la calificación pendiente #{pendiente['id']}: #{e.message}")
    raise PreguntaFallidaError
  end

  def run_client(&block)
    Telegram::Bot::Client.run(@token, logger: @logger) { |bot| block.call bot }
  end

  def handle_message(message, bot)
    return unless MENSAJES_QUE_SE_ATIENDEN.any? { |tipo| message.is_a?(tipo) }

    Thread.current[:cid] = correlation_id_de(message)
    SemanticLogger.tagged(Thread.current[:cid]) do
      @logger.info "Mensaje recibido de #{message.from.id}"
      Routes.new.handle(bot, message)
      @logger.info 'Mensaje respondido'
    rescue StandardError => e
      @logger.error "Error al procesar el mensaje: #{e.message}"
    end
  end

  def correlation_id_de(message)
    return "cid:#{message.id}" if message.is_a?(Telegram::Bot::Types::CallbackQuery)

    "cid:#{message.chat.id}-#{message.message_id}"
  end
end
