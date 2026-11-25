require 'faraday'
require 'semantic_logger'
require_relative 'errores'
require_relative 'opciones_de_contenido'

class ConectorApi # rubocop:disable Metrics/ClassLength
  CABECERA_CORRELATION_ID = 'cid'.freeze
  ERRORES_AL_AGREGAR_A_LISTA = { 403 => UsuarioNoRegistradoError, 404 => ContenidoInexistenteError, 409 => ContenidoYaEnListaError }.freeze
  SEGUNDOS_DE_ESPERA = 5

  def initialize(api_url, logger: SemanticLogger['ConectorApi'])
    @api_url = api_url
    @logger = logger
    @conexion = Faraday.new(request: { open_timeout: SEGUNDOS_DE_ESPERA, timeout: SEGUNDOS_DE_ESPERA })
  end

  def registrado?(telegram_id)
    response = pedir(:get, "/usuarios?telegram_id=#{telegram_id}")
    raise ErrorDeApi, "La API respondió HTTP #{response.status} al consultar la cuenta" unless response.status == 200

    JSON.parse(response.body).any?
  end

  def registrar(telegram_id, email)
    response = pedir(:post, '/usuarios', { telegram_id:, email: })
    raise MailInvalidoError if response.status == 400
    raise MailYaRegistradoError if mail_ya_registrado?(response)
    raise CuentaYaRegistradaError if response.status == 409
    raise ErrorDeApi, "La API respondió HTTP #{response.status} al registrar la cuenta" unless response.status == 201
  end

  def novedades_semanales(telegram_id)
    response = pedir(:get, '/novedades/semanales', { telegram_id: })
    raise UsuarioNoRegistradoError if response.status == 403
    raise ErrorDeApi, "La API respondió HTTP #{response.status} al pedir las novedades" unless response.status == 200

    JSON.parse(response.body)
  end

  def recomendaciones(telegram_id, genero)
    response = pedir(:get, '/recomendaciones', { telegram_id:, genero: }.compact)
    raise UsuarioNoRegistradoError if response.status == 403
    raise GeneroNoConfiguradoError if response.status == 400
    raise ErrorDeApi, "La API respondió HTTP #{response.status} al pedir una recomendación" unless response.status == 200

    JSON.parse(response.body)
  end

  def calificaciones_pendientes
    response = pedir(:get, '/calificaciones/pendientes')
    raise ErrorDeApi, "La API respondió HTTP #{response.status} al pedir las calificaciones pendientes" unless response.status == 200

    JSON.parse(response.body)
  end

  def marcar_calificacion_preguntada(id)
    response = pedir(:patch, "/calificaciones/pendientes/#{id}", { preguntada: true })
    raise ErrorDeApi, "La API respondió HTTP #{response.status} al marcar como preguntada la calificación pendiente" unless response.status == 200
  end

  def calificar(telegram_id, imdb_id, puntaje)
    response = pedir(:post, '/calificaciones', { telegram_id:, imdb_id:, puntaje: })
    raise ContenidoYaCalificadoError if response.status == 409
    raise ErrorDeApi, "La API respondió HTTP #{response.status} al registrar la calificación" unless response.status == 201

    JSON.parse(response.body)
  end

  def lista_para_ver(telegram_id)
    response = pedir(:get, '/lista-para-ver', { telegram_id: })
    raise UsuarioNoRegistradoError if response.status == 403
    raise ErrorDeApi, "La API respondió HTTP #{response.status} al pedir la lista para ver" unless response.status == 200

    JSON.parse(response.body)
  end

  def agregar_a_lista_por_titulo(telegram_id, titulo) = agregar_a_lista({ telegram_id:, titulo: })

  def agregar_a_lista_elegidos(telegram_id, imdb_ids) = agregar_a_lista({ telegram_id:, imdb_ids: })

  def quitar_de_lista_por_titulo(telegram_id, titulo); end

  def informacion_de_contenido(telegram_id, titulo) = pedir_informacion('/contenidos/informacion', { titulo:, telegram_id: })

  def informacion_de_contenido_elegido(telegram_id, imdb_id) = pedir_informacion("/contenidos/#{imdb_id}/informacion", { telegram_id: })

  private

  def pedir(metodo, ruta, datos = nil)
    url = "#{@api_url}#{ruta}"
    response = metodo == :get ? @conexion.get(url, datos, cabeceras) : @conexion.public_send(metodo, url, datos.to_json, cabeceras)
    @logger.info("#{metodo.upcase} #{url}: HTTP #{response.status}")
    response
  rescue Faraday::Error => e
    raise ErrorDeApi, "La API no respondió a #{metodo.upcase} #{ruta}: #{e.class}"
  end

  def agregar_a_lista(datos)
    response = pedir(:post, '/lista-para-ver', datos)
    error = ERRORES_AL_AGREGAR_A_LISTA[response.status]
    raise error if error
    return OpcionesDeContenido.new(opciones: JSON.parse(response.body)) if response.status == 300
    raise ErrorDeApi, "La API respondió HTTP #{response.status} al agregar a la lista para ver" unless response.status == 201

    JSON.parse(response.body)
  end

  def pedir_informacion(ruta, parametros)
    response = pedir(:get, ruta, parametros)
    estado = response.status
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
