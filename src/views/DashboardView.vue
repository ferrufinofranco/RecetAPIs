<script setup>
import { computed, nextTick, ref } from 'vue'
import GraficoBarras from '@/components/admin/GraficoBarras.vue'
import GraficoModeracion from '@/components/admin/GraficoModeracion.vue'
import IndicadorEstadistica from '@/components/admin/IndicadorEstadistica.vue'
import { useDashboard } from '@/composables/useDashboard'

const { categoria, categoriaAplicada, opciones, datos, cargando, error, cargar, restablecer } = useDashboard()
const fecha = ref(null)
const formatoNumero = new Intl.NumberFormat('es-AR')
const formatoFecha = new Intl.DateTimeFormat('es-AR', {
  dateStyle: 'medium', timeStyle: 'short', timeZone: 'America/Argentina/Buenos_Aires',
})

const tarjetas = [
  { clave: 'recetas_publicadas', titulo: 'Recetas publicadas', icono: 'recetas', descripcion: 'Recetas únicas con publicación vigente.' },
  { clave: 'versiones_pendientes', titulo: 'Versiones pendientes', icono: 'pendientes', descripcion: 'Versiones por revisar de recetas sin baja.' },
  { clave: 'autores_distintos', titulo: 'Autores publicados', icono: 'autores', descripcion: 'Autores distintos con recetas vigentes.' },
  { clave: 'ingredientes_activos', titulo: 'Ingredientes activos', icono: 'ingredientes', descripcion: 'Disponibles para nuevas recetas.' },
]
const indicadores = computed(() => datos.value ? tarjetas.map((tarjeta) => ({
  ...tarjeta, valor: formatoNumero.format(datos.value[tarjeta.clave]),
})) : [])

async function imprimir() {
  fecha.value = new Date()
  await nextTick()
  window.print()
}
</script>

<template>
  <section class="dashboard" aria-labelledby="titulo-estadisticas">
    <header class="dashboard-cabecera">
      <h2 id="titulo-estadisticas">Estadísticas</h2>
      <button v-if="datos" type="button" @click="imprimir">Exportar PDF</button>
    </header>

    <div v-if="opciones.length" class="dashboard-filtros" role="group" aria-label="Filtros del catálogo">
      <div class="campo">
        <label for="estadisticas-categoria">Categoría</label>
        <select id="estadisticas-categoria" v-model="categoria" aria-describedby="alcance-categoria">
          <option value="">Todas las categorías</option>
          <option v-for="opcion in opciones" :key="opcion.id" :value="opcion.id">{{ opcion.nombre }}</option>
        </select>
      </div>
      <button v-if="categoria" type="button" class="boton-secundario" @click="restablecer">Restablecer filtro</button>
      <p id="alcance-categoria" class="nota-estadistica">La categoría filtra las publicaciones, los autores y los rankings de categorías e ingredientes. Moderación e ingredientes activos son totales generales.</p>
    </div>

    <p v-if="cargando" role="status">Cargando estadísticas…</p>
    <div v-else-if="error" class="mensaje-error">
      <p role="alert">{{ error }}</p>
      <button type="button" class="boton-secundario" @click="cargar">Reintentar</button>
    </div>

    <div v-else-if="datos" class="informe-estadisticas">
      <header class="informe-cabecera">
        <p class="informe-marca">RecetAPIs</p>
        <h2>Informe de estadísticas</h2>
        <p v-if="fecha">Generado el <time :datetime="fecha.toISOString()">{{ formatoFecha.format(fecha) }}</time> (Buenos Aires)</p>
        <p>Categoría aplicada: {{ categoriaAplicada }}</p>
        <p>El filtro se aplica al catálogo y a la participación de autores. Moderación e ingredientes activos son totales generales.</p>
      </header>

      <dl class="dashboard-indicadores" aria-label="Indicadores principales">
        <IndicadorEstadistica v-for="indicador in indicadores" :key="indicador.clave"
          :titulo="indicador.titulo" :valor="indicador.valor" :descripcion="indicador.descripcion" :icono="indicador.icono" />
      </dl>

      <div class="dashboard-paneles">
        <GraficoBarras id="titulo-estadisticas-categorias" titulo="Recetas por categoría"
          descripcion="Las 10 categorías principales. Cada receta cuenta una vez por categoría. La suma puede superar el total de recetas."
          vacio="No hay recetas publicadas por categoría para esta selección." :filas="datos.categorias" />
        <GraficoBarras id="titulo-estadisticas-ingredientes" titulo="Ingredientes más utilizados"
          descripcion="Los 10 ingredientes presentes en más recetas vigentes, según cuántas recetas distintas los incluyen."
          vacio="No hay ingredientes en las recetas publicadas de esta selección."
          :filas="datos.ingredientes" color="var(--acento)" />
        <GraficoModeracion :cantidades="datos.moderacion" />
        <section class="panel-estadistico" aria-labelledby="titulo-estadisticas-autores">
          <h3 id="titulo-estadisticas-autores">Participación de autores</h3>
          <p class="nota-estadistica">Hasta 10 autores, ordenados por cantidad de recetas publicadas vigentes.</p>
          <table v-if="datos.autores.length" aria-labelledby="titulo-estadisticas-autores">
            <thead><tr><th scope="col">Autor</th><th scope="col">Recetas</th></tr></thead>
            <tbody>
              <tr v-for="({ nombre, cantidad }, indice) in datos.autores" :key="indice">
                <td>{{ nombre }}</td><td>{{ formatoNumero.format(cantidad) }}</td>
              </tr>
            </tbody>
          </table>
          <p v-else class="sin-resultados">No hay autores con recetas publicadas para esta selección.</p>
        </section>
      </div>
    </div>
  </section>
</template>

<style scoped>
.dashboard-cabecera { display: flex; flex-wrap: wrap; align-items: center; justify-content: space-between; gap: .75rem; margin-bottom: 1rem; }
.dashboard .dashboard-cabecera h2 { margin: 0; font-size: clamp(1.6rem, 4vw, 2rem); }
.dashboard-filtros { display: grid; grid-template-columns: minmax(0, 20rem) auto; justify-content: start; align-items: end; gap: .5rem 1rem; margin-bottom: 1.1rem; }
.dashboard-filtros p { grid-column: 1 / -1; margin: 0; }
.dashboard-indicadores, .dashboard-paneles { display: grid; gap: .9rem; }
.dashboard-indicadores { grid-template-columns: repeat(4, minmax(0, 1fr)); margin: 0 0 .9rem; }
.dashboard-paneles { grid-template-columns: repeat(2, minmax(0, 1fr)); }
.dashboard :deep(.panel-estadistico) { min-width: 0; padding: 1.15rem; border: 1px solid var(--borde); border-radius: 12px; background: var(--superficie); }
.dashboard :deep(h3) { margin: 0 0 .4rem; font-size: 1.1rem; line-height: 1.3; }
.dashboard :deep(.nota-estadistica) { color: var(--texto-secundario); font-size: .88rem; line-height: 1.4; }
.dashboard :deep(.sin-resultados) { margin: 0; padding: .65rem; border-radius: 8px; background: var(--superficie-carga); }
table { width: 100%; border-collapse: collapse; font-size: .92rem; }
th, td { padding: .45rem .4rem; text-align: start; border-bottom: 1px solid var(--borde); overflow-wrap: anywhere; }
th:last-child, td:last-child { text-align: end; font-variant-numeric: tabular-nums; }
.informe-cabecera { display: none; }
@media screen and (max-width: 880px) {
  .dashboard-indicadores { grid-template-columns: repeat(2, minmax(0, 1fr)); }
}
@media screen and (max-width: 610px) {
  .dashboard-paneles, .dashboard-filtros { grid-template-columns: minmax(0, 1fr); }
  .dashboard-filtros button { justify-self: start; }
}
@media screen and (max-width: 360px) {
  .dashboard-indicadores { grid-template-columns: minmax(0, 1fr); }
}
@media print {
  .dashboard-cabecera, .dashboard-filtros { display: none; }
  .informe-cabecera { display: block; margin-bottom: 3mm; break-inside: avoid; }
  .informe-cabecera p { margin: 0 0 1mm; }
  .informe-cabecera .informe-marca { font-size: 11pt; font-weight: 700; color: var(--enlace); }
  .informe-cabecera h2 { font-size: 19pt; }
  .dashboard-indicadores, .dashboard-paneles { gap: 3mm; }
  .dashboard-indicadores { margin-bottom: 3mm; break-inside: avoid; }
  .dashboard :deep(.panel-estadistico) { padding: 3mm; break-inside: avoid; }
  .dashboard :deep(h3) { font-size: 11pt; }
  .dashboard :deep(.nota-estadistica) { font-size: 8pt; margin-bottom: 2mm; }
  table { font-size: 9pt; }
  th, td { padding: 1mm; }
  tr { break-inside: avoid; }
}
</style>

<style>
@page informe-recetapis { size: A4; margin: 12mm; background: #fff; }
@media print {
  html:has(#admin-panel-estadisticas:not([hidden]) .informe-estadisticas),
  body:has(#admin-panel-estadisticas:not([hidden]) .informe-estadisticas) { color-scheme: light; background: #fff; color: #1b211c; }
  body:has(#admin-panel-estadisticas:not([hidden]) .informe-estadisticas) { page: informe-recetapis; }
  #app:has(#admin-panel-estadisticas:not([hidden]) .informe-estadisticas) {
    color-scheme: light;
    --superficie: #fff;
    --superficie-carga: #fff;
    --texto-secundario: #414942;
    --borde: #a8b0a7;
    --enlace: #315f44;
    --acento: #97551e;
    --etiqueta-fondo: #f1f4ef;
  }
  #app:has(#admin-panel-estadisticas:not([hidden]) .informe-estadisticas) > :not(main),
  main:has(#admin-panel-estadisticas:not([hidden]) .informe-estadisticas) > :not(.administracion),
  .administracion:has(#admin-panel-estadisticas:not([hidden]) .informe-estadisticas) > :not(#admin-panel-estadisticas) {
    display: none;
  }
  main:has(#admin-panel-estadisticas:not([hidden]) .informe-estadisticas) {
    width: auto; min-height: 0; margin: 0; padding: 0 .4mm; font-size: 9pt; line-height: 1.35;
  }
  #admin-panel-estadisticas:not([hidden]):has(.informe-estadisticas) { padding: 0; border: 0; background: #fff; }
}
</style>
