const { run } = await import('/tmp/audit/scripts/vitest-shim.mjs');
for (const f of process.argv.slice(2)) {
  try {
    await import(f);
    await run(f.split('/packages/')[1]);
  } catch (e) {
    console.log(`${f}: LOAD ERROR ${e.message.slice(0, 300)}`);
  }
}
