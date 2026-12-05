import { afterEach, expect, it, vi } from 'vitest'
import { flushPromises, mount } from '@vue/test-utils'
import { createPinia } from 'pinia'
import { createMemoryHistory, createRouter, RouterView } from 'vue-router'
import DashboardView from '@/views/DashboardView.vue'
import rutas from '@/router'
import { crearAuthGuard } from '@/router/authGuard'
import { useAuthStore } from '@/stores/auth'
import { api } from '@/services/api'
import { getSupabaseMock, usuarioPrueba } from './vitest.setup'

const respuesta = {
  recetas_publicadas: 3, versiones_pendientes: 2, autores_distintos: 2, ingredientes_activos: 8,
  categorias: [{ nombre: 'Principal', cantidad: 3 }, { nombre: 'Postres', cantidad: 1 }],
  ingredientes: [{ nombre: 'Harina', cantidad: 2 }, { nombre: 'Pera', cantidad: 1 }],
  autores: [{ nombre: 'Cata', cantidad: 2 }, { nombre: 'Ale', cantidad: 1 }],
  moderacion: { publicada: 3, pendiente: 2, rechazada: 1, anterior: 1, descartada: 1 },
  opciones_categorias: [{ id: '9007199254740993', nombre: 'Postres' }],
}
const filtrada = {
  ...respuesta, recetas_publicadas: 1, autores_distintos: 1,
  categorias: [{ nombre: 'Postres', cantidad: 1 }],
  ingredientes: [{ nombre: 'Pera', cantidad: 1 }],
  autores: [{ nombre: 'Ale', cantidad: 1 }],
}
const vacia = {
  recetas_publicadas: 0, versiones_pendientes: 0, autores_distintos: 0, ingredientes_activos: 0,
  categorias: [], ingredientes: [], autores: [], moderacion: {}, opciones_categorias: [],
}

function mockEstadisticas(responder = () => respuesta) {
  api.defaults.adapter = vi.fn(async (config) => {
    expect(config.url).toBe('rpc/estadisticas_admin')
    expect(config.method).toBe('post')
    expect(config.headers.get('Authorization')).toBe('Bearer jwt-prueba')
    const { p_categoria_id } = JSON.parse(config.data)
    return { data: await responder(p_categoria_id), status: 200, headers: {}, config }
  })
}

const valores = (wrapper) => wrapper.findAll('.indicador strong').map((valor) => valor.text())
const boton = (wrapper, nombre) => wrapper.findAll('button').find((item) => item.text() === nombre)

afterEach(() => vi.restoreAllMocks())

it('presenta las cuatro métricas, las barras proporcionales, la distribución por versión y el ranking de autores', async () => {
  mockEstadisticas()
  const wrapper = mount(DashboardView)
  expect(wrapper.get('[role="status"]').text()).toContain('Cargando estadísticas')
  await flushPromises()
  expect(valores(wrapper)).toEqual(['3', '2', '2', '8'])
  expect(wrapper.findAll('.barras').map((lista) => lista.findAll('li strong').map((celda) => celda.text())))
    .toEqual([['3', '1'], ['2', '1']])
  expect(wrapper.findAll('.barra > span')[3].element.style.width).toBe('50%')
  expect(wrapper.get('.moderacion-total strong').text()).toBe('8')
  expect(wrapper.findAll('.moderacion-leyenda li').map((fila) => fila.text().replace(/\s/g, '')))
    .toEqual(['Publicadas337,5%', 'Pendientes225%', 'Rechazadas112,5%', 'Anteriores112,5%', 'Descartadas112,5%'])
  expect(wrapper.get('.dona').element.style.backgroundImage).toContain('100%')
  expect(wrapper.findAll('tbody tr').map((fila) => fila.findAll('td').map((celda) => celda.text())))
    .toEqual([['Cata', '2'], ['Ale', '1']])
})

it('aplica y restablece la categoría, conserva las métricas generales e imprime la selección visible', async () => {
  const peticiones = []
  mockEstadisticas((categoria) => {
    peticiones.push(categoria)
    return categoria ? filtrada : respuesta
  })
  const wrapper = mount(DashboardView)
  const imprimir = vi.spyOn(window, 'print').mockImplementation(() => {
    expect(wrapper.get('.informe-cabecera').text()).toContain('Categoría aplicada: Postres')
    expect(wrapper.get('time').attributes('datetime')).toBeTruthy()
    expect(valores(wrapper)).toEqual(['1', '2', '1', '8'])
  })
  await flushPromises()
  await wrapper.get('select').setValue('9007199254740993')
  await flushPromises()
  expect(wrapper.get('tbody').text()).toContain('Ale')
  expect(wrapper.get('tbody').text()).not.toContain('Cata')
  await boton(wrapper, 'Exportar PDF').trigger('click')
  expect(imprimir).toHaveBeenCalledOnce()
  await boton(wrapper, 'Restablecer filtro').trigger('click')
  await flushPromises()
  expect(wrapper.get('select').element.value).toBe('')
  expect(valores(wrapper)).toEqual(['3', '2', '2', '8'])
  expect(peticiones).toEqual([null, '9007199254740993', null])
})

it('ignora una respuesta de un filtro anterior que llega tarde', async () => {
  let responderFiltro
  mockEstadisticas((categoria) => categoria ? new Promise((resolver) => { responderFiltro = resolver }) : respuesta)
  const wrapper = mount(DashboardView)
  await flushPromises()
  await wrapper.get('select').setValue('9007199254740993')
  await flushPromises()
  expect(boton(wrapper, 'Exportar PDF')).toBeUndefined()
  await boton(wrapper, 'Restablecer filtro').trigger('click')
  await flushPromises()
  responderFiltro(filtrada)
  await flushPromises()
  expect(valores(wrapper)).toEqual(['3', '2', '2', '8'])
})

it('muestra ceros y estados vacíos sin dibujar segmentos ni dividir por cero', async () => {
  mockEstadisticas(() => vacia)
  const wrapper = mount(DashboardView)
  await flushPromises()
  expect(valores(wrapper)).toEqual(['0', '0', '0', '0'])
  expect(wrapper.findAll('.sin-resultados')).toHaveLength(4)
  expect(wrapper.find('.dona').exists()).toBe(false)
  expect(wrapper.find('.barra').exists()).toBe(false)
  expect(wrapper.text()).not.toMatch(/NaN|Infinity/)
})

it('permite reintentar un error de consulta sin exportar datos incompletos', async () => {
  const consultar = vi.fn().mockRejectedValueOnce(new Error('Sin conexión')).mockResolvedValue(respuesta)
  mockEstadisticas(consultar)
  const wrapper = mount(DashboardView)
  await flushPromises()
  expect(wrapper.get('[role="alert"]').text()).toContain('No pudimos cargar las estadísticas')
  expect(boton(wrapper, 'Exportar PDF')).toBeUndefined()
  await boton(wrapper, 'Reintentar').trigger('click')
  await flushPromises()
  expect(valores(wrapper)).toEqual(['3', '2', '2', '8'])
  expect(consultar).toHaveBeenCalledTimes(2)
})

it.each([[null, 'login'], ['usuario', 'acceso-denegado'], ['admin', 'admin']])(
  'restringe la pestaña en la ruta real con el rol %s', async (rol, destino) => {
    if (!rol) getSupabaseMock().auth.getSession.mockResolvedValue({ data: { session: null }, error: null })
    const pinia = createPinia()
    const admin = rutas.options.routes.find(({ name }) => name === 'admin')
    const marcador = { template: '<p>Fin de navegación</p>' }
    const router = createRouter({ history: createMemoryHistory(), routes: [admin,
      { path: '/', name: 'catalogo', component: marcador },
      { path: '/login', name: 'login', component: marcador },
      { path: '/acceso-denegado', name: 'acceso-denegado', component: marcador },
    ] })
    router.beforeEach(crearAuthGuard(useAuthStore(pinia)))
    api.defaults.adapter = vi.fn(async (config) => {
      const data = config.url === 'profiles' ? [{ ...usuarioPrueba, rol }]
        : config.url === 'rpc/estadisticas_admin' ? respuesta : []
      return { data, status: 200, headers: {}, config }
    })
    await router.push('/admin')
    const wrapper = mount(RouterView, { global: { plugins: [pinia, router] } })
    expect(router.currentRoute.value.name).toBe(destino)
    expect(wrapper.find('#admin-tab-estadisticas').exists()).toBe(rol === 'admin')
    const lecturas = () => api.defaults.adapter.mock.calls.filter(([config]) => config.url === 'rpc/estadisticas_admin')
    expect(lecturas()).toHaveLength(0)
    if (rol === 'admin') {
      await wrapper.get('#admin-tab-estadisticas').trigger('click')
      await vi.waitFor(() => expect(valores(wrapper)).toEqual(['3', '2', '2', '8']))
      expect(lecturas()).toHaveLength(1)
    }
  },
)

it('muestra la denegación del servidor si el rol dejó de ser administrador', async () => {
  mockEstadisticas(() => { throw { response: { status: 403 } } })
  const wrapper = mount(DashboardView)
  await flushPromises()
  expect(wrapper.get('[role="alert"]').text()).toContain('sesión de administrador')
  expect(wrapper.find('.informe-estadisticas').exists()).toBe(false)
})

it('identifica una RPC ausente en PostgREST y permite reintentar cuando se habilita', async () => {
  const consultar = vi.fn()
    .mockRejectedValueOnce({ response: { status: 404, data: { code: 'PGRST202' } } })
    .mockResolvedValue(respuesta)
  mockEstadisticas(consultar)
  const wrapper = mount(DashboardView)
  await flushPromises()
  expect(wrapper.get('[role="alert"]').text()).toContain('Verificá la migración 17')
  expect(wrapper.find('.informe-estadisticas').exists()).toBe(false)
  await boton(wrapper, 'Reintentar').trigger('click')
  await flushPromises()
  expect(valores(wrapper)).toEqual(['3', '2', '2', '8'])
})
