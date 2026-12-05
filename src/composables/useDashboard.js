import { computed, onBeforeUnmount, ref, shallowRef, watch } from 'vue'
import { useListadoAdministracion } from './useListadoAdministracion'
import { obtenerEstadisticas } from '@/services/estadisticas'

export function useDashboard() {
  const categoria = ref('')
  const opciones = ref([])
  const datos = shallowRef(null)
  const cargando = ref(true)
  const error = ref('')
  let solicitud

  const categoriaAplicada = computed(() => (
    opciones.value.find(({ id }) => id === categoria.value)?.nombre ?? 'Todas las categorías'
  ))

  function restablecer() {
    categoria.value = ''
  }

  async function cargar() {
    solicitud?.abort()
    const actual = new AbortController()
    solicitud = actual
    const filtro = categoria.value
    cargando.value = true
    error.value = ''
    datos.value = null

    try {
      const respuesta = await obtenerEstadisticas(filtro, actual.signal)
      if (actual.signal.aborted) return
      opciones.value = respuesta.opciones_categorias
      if (filtro && !opciones.value.some(({ id }) => id === filtro)) {
        restablecer()
        return
      }
      datos.value = respuesta
    } catch (causa) {
      if (actual.signal.aborted) return
      const respuesta = causa.response
      if (respuesta?.data?.code === 'PGRST202') {
        error.value = 'La consulta de estadísticas no está disponible en Supabase. Verificá la migración 17 y volvé a intentar.'
      } else if ([401, 403].includes(respuesta?.status)) {
        error.value = 'Se necesita una sesión de administrador para consultar estadísticas.'
      } else {
        error.value = 'No pudimos cargar las estadísticas. Volvé a intentar.'
      }
    } finally {
      if (!actual.signal.aborted) cargando.value = false
    }
  }

  useListadoAdministracion(cargar)
  watch(categoria, cargar)
  onBeforeUnmount(() => solicitud?.abort())

  return { categoria, categoriaAplicada, opciones, datos, cargando, error, cargar, restablecer }
}
