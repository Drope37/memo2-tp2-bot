require 'faraday'
require 'semantic_logger'
require_relative 'errores'
require_relative 'opciones_de_contenido'

class ConectorApi # rubocop:disable Metrics/ClassLength
  CABECERA_CORRELATION_ID = 'cid'.freeze

  def initialize(api_url, logger: SemanticLogger['ConectorApi'])
    @api_url = api_url
    @logger = logger
  end

  def registrado?(telegram_id)
    url = "#{@api_url}/usuarios?telegram_id=#{telegram_id}"
    response = Faraday.get(url, nil, cabeceras)
    @logger.info("GET #{url}: HTTP #{response.status}")
    raise ErrorDeApi, "La API respondió HTTP #{response.status} al consultar la cuenta" unless response.status == 200

    JSON.parse(response.body).any?
  end

  def registrar(telegram_id, email)
    url = "#{@api_url}/usuarios"
    response = Faraday.post(url, { telegram_id:, email: }.to_json, cabeceras)
    @logger.info("POST #{url}: HTTP #{response.status}")

    raise MailInvalidoError if response.status == 400
    raise MailYaRegistradoError if mail_ya_registrado?(response)
    raise CuentaYaRegistradaError if response.status == 409
    raise ErrorDeApi, "La API respondió HTTP #{response.status} al registrar la cuenta" unless response.status == 201
  end

  def novedades_semanales(telegram_id)
    response = Faraday.get("#{@api_url}/novedades/semanales", { telegram_id: }, cabeceras)
    @logger.info("GET #{@api_url}/novedades/semanales: HTTP #{response.status}")
    raise UsuarioNoRegistradoError if response.status == 403

    JSON.parse(response.body)
  end

  def recomendaciones(telegram_id, genero)
    parametros = { telegram_id:, genero: }.compact
    response = Faraday.get("#{@api_url}/recomendaciones", parametros, cabeceras)
    @logger.info("GET #{@api_url}/recomendaciones: HTTP #{response.status}")
    raise UsuarioNoRegistradoError if response.status == 403
    raise GeneroNoConfiguradoError if response.status == 400
    raise ErrorDeApi, "La API respondió HTTP #{response.status} al pedir una recomendación" unless response.status == 200

    JSON.parse(response.body)
  end

  def calificaciones_pendientes
    url = "#{@api_url}/calificaciones/pendientes"
    response = Faraday.get(url, nil, cabeceras)
    @logger.info("GET #{url}: HTTP #{response.status}")
    raise ErrorDeApi, "La API respondió HTTP #{response.status} al pedir las calificaciones pendientes" unless response.status == 200

    JSON.parse(response.body)
  end

  def marcar_calificacion_preguntada(id)
    url = "#{@api_url}/calificaciones/pendientes/#{id}"
    response = Faraday.patch(url, { preguntada: true }.to_json, cabeceras)
    @logger.info("PATCH #{url}: HTTP #{response.status}")
    raise ErrorDeApi, "La API respondió HTTP #{response.status} al marcar como preguntada la calificación pendiente" unless response.status == 200
  end

  def calificar(telegram_id, imdb_id, puntaje)
    url = "#{@api_url}/calificaciones"
    response = Faraday.post(url, { telegram_id:, imdb_id:, puntaje: }.to_json, cabeceras)
    @logger.info("POST #{url}: HTTP #{response.status}")
    raise ContenidoYaCalificadoError if response.status == 409
    raise ErrorDeApi, "La API respondió HTTP #{response.status} al registrar la calificación" unless response.status == 201

    JSON.parse(response.body)
  end

  def lista_para_ver(telegram_id)
    url = "#{@api_url}/lista-para-ver"
    response = Faraday.get(url, { telegram_id: }, cabeceras)
    @logger.info("GET #{url}: HTTP #{response.status}")
    raise UsuarioNoRegistradoError if response.status == 403
    raise ErrorDeApi, "La API respondió HTTP #{response.status} al pedir la lista para ver" unless response.status == 200

    JSON.parse(response.body)
  end

  def agregar_a_lista_por_titulo(telegram_id, titulo)
    url = "#{@api_url}/lista-para-ver"
    response = Faraday.post(url, { telegram_id:, titulo: }.to_json, cabeceras)
    @logger.info("POST #{url}: HTTP #{response.status}")
    return OpcionesDeContenido.new(opciones: JSON.parse(response.body)) if response.status == 300

    JSON.parse(response.body)
  end

  def informacion_de_contenido(telegram_id, titulo) = pedir_informacion("#{@api_url}/contenidos/informacion", { titulo:, telegram_id: })

  def informacion_de_contenido_elegido(telegram_id, imdb_id) = pedir_informacion("#{@api_url}/contenidos/#{imdb_id}/informacion", { telegram_id: })

  private

  def pedir_informacion(url, parametros)
    response = Faraday.get(url, parametros, cabeceras)
    estado = response.status
    @logger.info("GET #{url}: HTTP #{estado}")
    raise UsuarioNoRegistradoError if estado == 403
    raise error_de_contenido_no_encontrado(response) if estado == 404
    return OpcionesDeContenido.new(opciones: JSON.parse(response.body)) if estado == 300
    raise ErrorDeApi, "La API respondió HTTP #{estado} al pedir información" unless estado == 200

    JSON.parse(response.body)
  end

  def error_de_contenido_no_encontrado(response)
    informacion_no_encontrada?(response) ? InformacionNoEncontradaError : ContenidoInexistenteError
  end

  def informacion_no_encontrada?(response)
    response.status == 404 && JSON.parse(response.body.to_s)['error'] == 'No hay información del contenido'
  rescue JSON::ParserError
    false
  end

  def mail_ya_registrado?(response)
    response.status == 409 && JSON.parse(response.body.to_s)['error'] == 'El mail ya está registrado'
  rescue JSON::ParserError
    false
  end

  def cabeceras
    { 'Content-Type' => 'application/json', CABECERA_CORRELATION_ID => Thread.current[:cid] }.compact
  end
end
