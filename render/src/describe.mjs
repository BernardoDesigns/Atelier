// Source of the page-side function that names an element: tag, #id, first class, [data-slot="..."], capped at
// 120 characters, for example `table#grid.data-grid[data-slot="table"]`. One copy, used by the overflow
// culprit (run.mjs) and by the motion checks (motion.mjs), so both name elements the same way.
export const DESCRIBE_SRC = `((el) => {
  const cls = (el.getAttribute('class') || '').trim().split(/\\s+/)[0];
  const slot = el.getAttribute('data-slot');
  return (el.tagName.toLowerCase() + (el.id ? '#' + el.id : '') + (cls ? '.' + cls : '') + (slot ? '[data-slot="' + slot + '"]' : '')).slice(0, 120);
})`;
