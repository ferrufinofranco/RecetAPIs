<script setup>
import { computed } from 'vue'

const props = defineProps({ cantidades: { type: Object, required: true } })

const estados = [
  { id: 'publicada', nombre: 'Publicadas', color: '#53906b' },
  { id: 'pendiente', nombre: 'Pendientes', color: '#ce942e' },
  { id: 'rechazada', nombre: 'Rechazadas', color: '#c55e62' },
  { id: 'anterior', nombre: 'Anteriores', color: '#6886b4' },
  { id: 'descartada', nombre: 'Descartadas', color: '#8d799b' },
]
const formato = new Intl.NumberFormat('es-AR')
const porcentaje = new Intl.NumberFormat('es-AR', { style: 'percent', maximumFractionDigits: 1 })
const total = computed(() => estados.reduce((suma, { id }) => suma + (props.cantidades[id] ?? 0), 0))
const filas = computed(() => estados.map((estado) => {
  const cantidad = props.cantidades[estado.id] ?? 0
  return { ...estado, cantidad, proporcion: total.value ? cantidad / total.value : 0 }
}))
const gradiente = computed(() => {
  let acumulado = 0
  const segmentos = filas.value.filter(({ cantidad }) => cantidad > 0).map(({ cantidad, color }) => {
    const inicio = acumulado / total.value * 100
    acumulado += cantidad
    return `${color} ${inicio}% ${acumulado / total.value * 100}%`
  })
  return segmentos.length ? `conic-gradient(${segmentos.join(', ')})` : ''
})
</script>

<template>
  <section class="panel-estadistico" aria-labelledby="titulo-moderacion-estadisticas">
    <h3 id="titulo-moderacion-estadisticas">Estados de moderación</h3>
    <p class="nota-estadistica">Todas las versiones de recetas sin baja, incluidas las históricas. Se excluyen las versiones de recetas eliminadas.</p>
    <template v-if="total">
      <div class="moderacion-resumen">
        <div class="dona" aria-hidden="true" :style="{ backgroundImage: gradiente }"></div>
        <p class="moderacion-total"><strong>{{ formato.format(total) }}</strong> versiones en total</p>
      </div>
      <ul class="moderacion-leyenda" aria-label="Distribución por estado" role="list">
        <li v-for="fila in filas" :key="fila.id">
          <span class="muestra" aria-hidden="true" :style="{ backgroundColor: fila.color }"></span>
          <span>{{ fila.nombre }}</span>
          <strong>{{ formato.format(fila.cantidad) }}</strong>
          <span>{{ porcentaje.format(fila.proporcion) }}</span>
        </li>
      </ul>
    </template>
    <p v-else class="sin-resultados">No hay versiones para mostrar.</p>
  </section>
</template>

<style scoped>
.moderacion-resumen { display: grid; justify-items: center; width: min(10rem, 100%); margin: 0 auto 1rem; position: relative; }
.dona { width: 100%; aspect-ratio: 1; display: grid; place-items: center; border-radius: 50%; }
.dona::after { content: ''; width: 72%; aspect-ratio: 1; border-radius: inherit; background: var(--superficie); }
.moderacion-total { position: absolute; inset: 0; margin: 0; display: grid; align-content: center; justify-items: center; font-size: .8rem; }
.moderacion-total strong { font-size: 1.45rem; line-height: 1.2; }
.moderacion-leyenda { margin: 0; padding: 0; list-style: none; font-size: .9rem; font-variant-numeric: tabular-nums; }
.moderacion-leyenda > li { display: grid; grid-template-columns: .7rem minmax(0, 1fr) auto 7ch; align-items: center; gap: .5rem; padding: .25rem 0; border-top: 1px solid var(--borde); }
.moderacion-leyenda li > :last-child { text-align: right; }
.muestra { width: .65rem; height: .65rem; border-radius: 50%; }
@media print {
  .moderacion-resumen { width: 29mm; margin-bottom: 2mm; }
  .moderacion-total { font-size: 7pt; }
  .moderacion-total strong { font-size: 13pt; }
  .moderacion-leyenda { font-size: 9pt; }
  .moderacion-leyenda > li { padding: .5mm 0; }
  .dona, .dona::after, .muestra { print-color-adjust: exact; -webkit-print-color-adjust: exact; }
}
</style>
