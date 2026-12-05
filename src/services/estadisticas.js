import { api } from './api'

export async function obtenerEstadisticas(categoriaId, signal) {
  const { data } = await api.post('rpc/estadisticas_admin', {
    p_categoria_id: categoriaId || null,
  }, { signal })
  return data
}
