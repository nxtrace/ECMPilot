<script setup>
import { defineAsyncComponent, computed, ref, onMounted, onUnmounted } from 'vue'
const props = defineProps({ kind: String, zh: Boolean, compact: Boolean, defer: Boolean })
const options = computed(() => {
  if (props.kind === 'agent') return { install:true }
  if (props.kind === 'server') return { anchor: true }
  if (props.kind === 'panel') return { panel: true }
  return props.compact ? { compact: true } : {}
})
const host = ref()
const visible = ref(!props.defer)
let observer
const toolFiles = import.meta.glob(['./lab/*.vue','./research/Results.vue','./help/HelpDemo.vue','./widgets/*.vue'])
const tools = Object.fromEntries(Object.entries(toolFiles).map(([name, load]) => [name.split('/').pop().replace('.vue',''), defineAsyncComponent(load)]))
const component = computed(() => tools[{
  path:'PathLab', fit:'SelfCheck', anchor:'AnchorLab', research:'Results', help:'HelpDemo', compatibility:'Compatibility',
  paths:'InstallPaths', agent:'AiPacks', downloads:'Downloads', server:'Downloads', panel:'Downloads', ai:'AiPacks', tasks:'TaskLinks', calculators:'Calculators'
}[props.kind]])
onMounted(() => {
  if (visible.value) return
  if (!('IntersectionObserver' in window)) { visible.value = true; return }
  observer = new IntersectionObserver(entries => {
    if (entries.some(entry => entry.isIntersecting)) { visible.value = true; observer.disconnect() }
  }, { rootMargin: '280px' })
  observer.observe(host.value)
})
onUnmounted(() => observer?.disconnect())
</script>
<template>
  <div ref="host" class="portal-tool" :class="['tool-'+kind, { waiting:!visible }]">
    <component :is="component" v-if="visible && component" :zh="zh" v-bind="options"/>
  </div>
</template>
