<script setup>
defineProps({
  titulo: { type: String, required: true },
  valor: { type: String, required: true },
  descripcion: { type: String, required: true },
  icono: { type: String, required: true },
})

const iconos = {
  recetas: 'M4 19V5a2 2 0 0 1 2-2h14v14H6a2 2 0 0 0 0 4h14M8 7h8M8 11h6',
  pendientes: 'M12 22a10 10 0 1 0 0-20 10 10 0 0 0 0 20ZM12 6v6l4 2',
  autores: 'M16 21v-2a4 4 0 0 0-4-4H6a4 4 0 0 0-4 4v2m20 0v-2a4 4 0 0 0-3-4M9 11a4 4 0 1 0 0-8 4 4 0 0 0 0 8Zm8-8a4 4 0 0 1 0 8',
  ingredientes: 'M4 20 14 10m-7 7C2 8 12 3 21 3c0 10-6 18-14 14Z',
}
</script>

<template>
  <div class="indicador">
    <dt>
      <svg aria-hidden="true" viewBox="0 0 24 24" fill="none" stroke="currentColor"
        stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round"><path :d="iconos[icono]" /></svg>
      {{ titulo }}
    </dt>
    <dd><strong>{{ valor }}</strong><span>{{ descripcion }}</span></dd>
  </div>
</template>

<style scoped>
.indicador { padding: 1rem; min-width: 0; border: 1px solid var(--borde); border-radius: 12px; background: var(--superficie); }
dt { display: flex; align-items: center; gap: .55rem; font-size: .93rem; font-weight: 700; line-height: 1.3; }
svg { flex: 0 0 auto; width: 1.8rem; height: 1.8rem; border-radius: 7px; padding: .32rem; color: var(--enlace); background: var(--etiqueta-fondo); }
dd { display: grid; gap: .35rem; margin: .6rem 0 0; }
strong { font-size: clamp(1.75rem, 4vw, 2.25rem); line-height: 1; font-variant-numeric: tabular-nums; }
dd span { color: var(--texto-secundario); font-size: .82rem; line-height: 1.3; }
@media print {
  .indicador { padding: 2.5mm; break-inside: avoid; }
  dt { font-size: 9pt; }
  dd { margin-top: 1.5mm; }
  dd span { font-size: 8pt; }
  strong { font-size: 16pt; }
}
</style>
