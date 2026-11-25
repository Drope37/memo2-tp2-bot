require_relative 'errores'
require_relative 'opciones_de_contenido'

class FiuFlix
  def initialize(conector_api, clasificador: nil, traductor: nil)
    @conector_api = conector_api
    @clasificador = clasificador
    @traductor = traductor
  end

  def necesita_mail?(user_id)
    !@conector_api.registrado?(user_id)
  end

  def registrar(telegram_id, email)
    @conector_api.registrar(telegram_id, email)
    true
  rescue ErrorDeApi
    false
  end

  def novedades_semanales(telegram_id)
    @conector_api.novedades_semanales(telegram_id)
  end

  def interpretar(texto)
    @clasificador.pedido(texto)
  end

  def calificar(telegram_id, imdb_id, puntaje)
    @conector_api.calificar(telegram_id, imdb_id, puntaje)
  end

  def preguntar_calificaciones_pendientes
    @conector_api.calificaciones_pendientes.each do |pendiente|
      yield pendiente
      @conector_api.marcar_calificacion_preguntada(pendiente['id'])
    rescue PreguntaFallidaError
      next
    end
  end

  def recomendacion(telegram_id, genero)
    @conector_api.recomendaciones(telegram_id, genero)
  end

  def lista_para_ver(telegram_id)
    @conector_api.lista_para_ver(telegram_id)
  end

  def agregar_a_lista_por_titulo(telegram_id, titulo)
    @conector_api.agregar_a_lista_por_titulo(telegram_id, titulo)
  end

  def agregar_a_lista_elegidos(telegram_id, imdb_ids)
    @conector_api.agregar_a_lista_elegidos(telegram_id, imdb_ids)
  end

  def quitar_de_lista_por_titulo(telegram_id, titulo)
    @conector_api.quitar_de_lista_por_titulo(telegram_id, titulo)
  end

  def quitar_de_lista_elegido(telegram_id, imdb_id)
    @conector_api.quitar_de_lista_elegido(telegram_id, imdb_id)
  end

  def informacion_de_contenido(telegram_id, titulo)
    informacion = @conector_api.informacion_de_contenido(telegram_id, titulo)
    return informacion if @traductor.nil? || informacion.is_a?(OpcionesDeContenido)

    con_sinopsis_traducida(informacion)
  end

  def informacion_de_contenido_elegido(telegram_id, imdb_id)
    con_sinopsis_traducida(@conector_api.informacion_de_contenido_elegido(telegram_id, imdb_id))
  end

  private

  def con_sinopsis_traducida(informacion)
    informacion.merge('sinopsis' => @traductor.traducir(informacion['sinopsis']))
  rescue ErrorDeTraduccion
    informacion
  end
end
