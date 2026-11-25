require 'json'
require 'semantic_logger'
require_relative 'errores'
require_relative 'opciones_de_contenido'
require_relative 'cliente_http_de_api'

class ConectorApi
  ERRORES_AL_AGREGAR_A_LISTA = { 403 => UsuarioNoRegistradoError, 404 => ContenidoInexistenteError, 409 => ContenidoYaEnListaError }.freeze

  def initialize(api_url, logger: SemanticLogger['ConectorApi'])
    @http = ClienteHttpDeApi.new(url_base: api_url, logger:)
  end

  def registrado?(telegram_id)
    response = @http.pedir(:get, "/usuarios?telegram_id=#{telegram_id}")
    respuesta_json(response, 200, 'consultar la cuenta').any?
  end

  def registrar(telegram_id, email)
    response = @http.pedir(:post, '/usuarios', { telegram_id:, email: })
    raise MailInvalidoError if response.status == 400
    raise MailYaRegistradoError if respondio_error?(response, 409, 'El mail ya está registrado')
    raise CuentaYaRegistradaError if response.status == 409

    respuesta_json(response, 201, 'registrar la cuenta', tipo: Hash)
    nil
  end

  def novedades_semanales(telegram_id)
    response = @http.pedir(:get, '/novedades/semanales', { telegram_id: })
    raise UsuarioNoRegistradoError if response.status == 403

    respuesta_json(response, 200, 'pedir las novedades')
  end

  def recomendaciones(telegram_id, genero)
    response = @http.pedir(:get, '/recomendaciones', { telegram_id:, genero: }.compact)
    raise UsuarioNoRegistradoError if response.status == 403
    raise GeneroNoConfiguradoError if response.status == 400

    respuesta_json(response, 200, 'pedir una recomendación')
  end

  def calificaciones_pendientes
    response = @http.pedir(:get, '/calificaciones/pendientes')
    respuesta_json(response, 200, 'pedir las calificaciones pendientes')
  end

  def marcar_calificacion_preguntada(id)
    response = @http.pedir(:patch, "/calificaciones/pendientes/#{id}", { preguntada: true })
    respuesta_json(response, 200, 'marcar como preguntada la calificación pendiente', tipo: Hash)
    nil
  end

  def calificar(telegram_id, imdb_id, puntaje)
    response = @http.pedir(:post, '/calificaciones', { telegram_id:, imdb_id:, puntaje: })
    raise ContenidoYaCalificadoError if response.status == 409

    respuesta_json(response, 201, 'registrar la calificación', tipo: Hash)
  end

  def lista_para_ver(telegram_id)
    response = @http.pedir(:get, '/lista-para-ver', { telegram_id: })
    raise UsuarioNoRegistradoError if response.status == 403

    respuesta_json(response, 200, 'pedir la lista para ver')
  end

  def agregar_a_lista_por_titulo(telegram_id, titulo) = agregar_a_lista({ telegram_id:, titulo: })

  def agregar_a_lista_elegidos(telegram_id, imdb_ids) = agregar_a_lista({ telegram_id:, imdb_ids: })

  def quitar_de_lista_por_titulo(telegram_id, titulo) = quitar_de_lista('/lista-para-ver', { telegram_id:, titulo: })

  def quitar_de_lista_elegido(telegram_id, imdb_id) = quitar_de_lista("/lista-para-ver/#{imdb_id}", { telegram_id: })

  def informacion_de_contenido(telegram_id, titulo) = pedir_informacion('/contenidos/informacion', { titulo:, telegram_id: })

  def informacion_de_contenido_elegido(telegram_id, imdb_id) = pedir_informacion("/contenidos/#{imdb_id}/informacion", { telegram_id: })

  private

  def agregar_a_lista(datos)
    response = @http.pedir(:post, '/lista-para-ver', datos)
    error = ERRORES_AL_AGREGAR_A_LISTA[response.status]
    raise error if error
    return OpcionesDeContenido.new(opciones: json_de(response, Array)) if response.status == 300

    respuesta_json(response, 201, 'agregar a la lista para ver', tipo: Hash)
  end

  def quitar_de_lista(ruta, parametros)
    response = @http.pedir(:delete, ruta, parametros)
    raise UsuarioNoRegistradoError if response.status == 403
    raise ContenidoNoEstaEnListaError if response.status == 404
    return OpcionesDeContenido.new(opciones: json_de(response, Array)) if response.status == 300

    respuesta_json(response, 200, 'quitar de la lista para ver', tipo: Hash)
  end

  def pedir_informacion(ruta, parametros)
    response = @http.pedir(:get, ruta, parametros)
    estado = response.status
    raise UsuarioNoRegistradoError if estado == 403
    raise error_de_contenido_no_encontrado(response) if estado == 404
    return OpcionesDeContenido.new(opciones: json_de(response, Array)) if estado == 300

    respuesta_json(response, 200, 'pedir información', tipo: Hash)
  end

  def error_de_contenido_no_encontrado(response)
    respondio_error?(response, 404, 'No hay información del contenido') ? InformacionNoEncontradaError : ContenidoInexistenteError
  end

  def respondio_error?(response, estado, mensaje) = response.status == estado && json_de(response, Hash)['error'] == mensaje

  def respuesta_json(response, estado_esperado, operacion, tipo: Array)
    raise ErrorDeApi, "La API respondió HTTP #{response.status} al #{operacion}" unless response.status == estado_esperado

    json_de(response, tipo)
  end

  def json_de(response, tipo)
    datos = JSON.parse(response.body.to_s)
    raise ErrorDeApi, "La API devolvió un JSON de formato inesperado (HTTP #{response.status})" unless datos.is_a?(tipo)

    datos
  rescue JSON::ParserError
    raise ErrorDeApi, "La API devolvió un cuerpo que no es JSON (HTTP #{response.status})"
  end
end
