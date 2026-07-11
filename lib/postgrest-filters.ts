function stripIlikeWildcards(value: string): string {
  return value.replace(/[%_\\]/g, "");
}

function quotePostgrestValue(value: string): string {
  return `"${value.replace(/\\/g, "\\\\").replace(/"/g, '\\"')}"`;
}

export function buildIlikeOrFilter(columns: string[], query: string): string {
  const pattern = quotePostgrestValue(`%${stripIlikeWildcards(query.trim())}%`);
  return columns.map((column) => `${column}.ilike.${pattern}`).join(",");
}
