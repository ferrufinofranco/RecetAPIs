<script setup>
import { computed } from 'vue'

const props = defineProps({
  id: { type: String, required: true },
  titulo: { type: String, required: true },
  descripcion: { type: String, required: true },
  vacio: { type: String, required: true },
  filas: { type: Array, required: true },
  color: { type: String, default: 'var(--enlace)' },
})

const formato = new Intl.NumberFormat('es-AR')
const maximo = computed(() => props.filas.reduce((mayor, { cantidad }) => Math.max(mayor, cantidad), 0))
</script>

<template>
  <section class="panel-estadistico" :aria-labelledby="id">
    <h3 :id="id">{{ titulo }}</h3>
    <p class="nota-estadistica">{{ descripcion }}</p>
    <ol v-if="maximo > 0" class="barras" role="list" :style="{ '--color-barra': color }">
      <li v-for="fila in filas" :key="fila.nombre">
        <span>{{ fila.nombre }}</span>
        <strong>{{ formato.format(fila.cantidad) }}</strong>
        <span class="barra" aria-hidden="true">
          <span :style="{ width: `${fila.cantidad / maximo * 100}%` }"></span>
        </span>
      </li>
    </ol>
    <p v-else class="sin-resultados">{{ vacio }}</p>
  </section>
</template>

<style scoped>
.barras { display: grid; gap: .63rem; margin: 0; padding: 0; list-style: none; }
.barras > li { display: grid; gap: .25rem .65rem; grid-template-columns: minmax(0, 1fr) auto; padding: 0; line-height: 1.3; }
strong { font-variant-numeric: tabular-nums; }
.barra { grid-column: 1 / -1; height: .5rem; border-radius: 999px; background: var(--etiqueta-fondo); }
.barra > span { display: block; height: 100%; border-radius: inherit; background: var(--color-barra); }
@media print {
  .barras { gap: 1.5mm; }
  .barras > li { gap: .75mm 2mm; font-size: 9pt; }
  .barra { height: 1.6mm; }
  .barra > span { print-color-adjust: exact; -webkit-print-color-adjust: exact; }
}
</style>
