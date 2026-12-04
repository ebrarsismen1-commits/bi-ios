// Writes the Ada catalog to `adan_items`. Run it with `npm run seed:emulator`.
// Against a real project it needs `--live`, so it cannot happen by accident.
import { CATALOG } from "./catalog";
import { db } from "./shared";

async function main(): Promise<void> {
  if (!process.env.FIRESTORE_EMULATOR_HOST && !process.argv.includes("--live")) {
    throw new Error("No emulator is set. Pass --live to write the catalog to a real project.");
  }
  const batch = db.batch();
  for (const item of CATALOG) batch.set(db.doc(`adan_items/${item.itemId}`), item);
  await batch.commit();
  console.log(`Wrote ${CATALOG.length} Ada pieces.`);
}

main().catch((error) => {
  console.error(error);
  process.exit(1);
});
