/** Runs inside `npm run test:emulator`: real callables and rules on the demo-bi emulators. */
import { test } from "node:test";
import assert from "node:assert/strict";

const PROJECT = "demo-bi";
const AUTH = "http://127.0.0.1:9099/identitytoolkit.googleapis.com/v1";
const FUNCTIONS = `http://127.0.0.1:5001/${PROJECT}/europe-west1`;
const DOCS = `http://127.0.0.1:8080/v1/projects/${PROJECT}/databases/(default)/documents`;

type User = { uid: string; token: string };

async function signUp(): Promise<User> {
  const response = await fetch(`${AUTH}/accounts:signUp?key=fake`, {
    method: "POST", headers: { "Content-Type": "application/json" }, body: JSON.stringify({ returnSecureToken: true }),
  });
  const body = (await response.json()) as { localId: string; idToken: string };
  return { uid: body.localId, token: body.idToken };
}

async function call(user: User, name: string, data: object): Promise<{ result?: any; error?: { status: string } }> {
  const response = await fetch(`${FUNCTIONS}/${name}`, {
    method: "POST",
    headers: { "Content-Type": "application/json", Authorization: `Bearer ${user.token}` },
    body: JSON.stringify({ data }),
  });
  return (await response.json()) as any;
}

async function read(user: User, path: string): Promise<number> {
  const response = await fetch(`${DOCS}/${path}`, { headers: { Authorization: `Bearer ${user.token}` } });
  return response.status;
}

async function writeProfile(user: User, fields: Record<string, unknown>): Promise<number> {
  const value = (v: unknown) => (typeof v === "string" ? { stringValue: v } : { integerValue: String(v) });
  const response = await fetch(`${DOCS}:commit`, {
    method: "POST",
    headers: { "Content-Type": "application/json", Authorization: `Bearer ${user.token}` },
    body: JSON.stringify({
      writes: [{
        update: {
          name: `projects/${PROJECT}/databases/(default)/documents/profiles/${user.uid}`,
          fields: Object.fromEntries(Object.entries(fields).map(([k, v]) => [k, value(v)])),
        },
        updateTransforms: [{ fieldPath: "updatedAt", setToServerValue: "REQUEST_TIME" }],
      }],
    }),
  });
  return response.status;
}

const profile = { nickname: "ada", level: 2, streak: 3, drops: 30, done: 1, total: 3, day: "2026-12-06" };

test("two people share an archipelago; a stranger sees nothing", async () => {
  const [ada, nar, stranger] = [await signUp(), await signUp(), await signUp()];

  assert.equal(await writeProfile(ada, profile), 200);
  assert.equal(await writeProfile(nar, { ...profile, nickname: "nar", done: 0 }), 200);
  assert.equal(await writeProfile(stranger, { ...profile, nickname: "x" }), 200);
  // Only the listed counts may be written, and done can not exceed total.
  assert.equal(await writeProfile(ada, { ...profile, done: 4 }), 403);
  assert.equal(await writeProfile(ada, { ...profile, habits: "su" }), 403);

  const created = await call(ada, "createCircle", { name: "  Sabah Koyu " });
  assert.ok(created.result, JSON.stringify(created));
  const { circleId, code } = created.result;
  assert.equal((await call(ada, "createCircle", { name: "İkinci" })).error?.status, "FAILED_PRECONDITION");
  assert.equal((await call(nar, "joinCircle", { code: "ZZZZZZ" })).error?.status, "NOT_FOUND");
  assert.ok((await call(nar, "joinCircle", { code: code.toLowerCase() })).result);

  assert.equal(await read(ada, `profiles/${nar.uid}`), 200);
  assert.equal(await read(nar, `circles/${circleId}`), 200);
  assert.equal(await read(stranger, `profiles/${ada.uid}`), 403);
  assert.equal(await read(stranger, `circles/${circleId}`), 403);
  assert.equal(await read(ada, `users/${nar.uid}`), 403);

  // Once a day each; only between neighbors.
  assert.ok((await call(ada, "interact", { to: nar.uid, kind: "drop" })).result);
  assert.equal((await call(ada, "interact", { to: nar.uid, kind: "drop" })).error?.status, "ALREADY_EXISTS");
  assert.ok((await call(ada, "interact", { to: nar.uid, kind: "nudge" })).result);
  assert.equal((await call(stranger, "interact", { to: ada.uid, kind: "applause" })).error?.status, "PERMISSION_DENIED");
  assert.equal((await call(ada, "interact", { to: nar.uid, kind: "message" })).error?.status, "INVALID_ARGUMENT");

  const circle = await fetch(`${DOCS}/circles/${circleId}`, { headers: { Authorization: `Bearer ${nar.token}` } });
  const fields = ((await circle.json()) as any).fields;
  assert.equal(fields.drops.mapValue.fields[nar.uid].integerValue, "1");

  // Leaving ends the neighborhood; the last one out removes the archipelago.
  assert.ok((await call(nar, "leaveCircle", {})).result);
  assert.equal(await read(ada, `profiles/${nar.uid}`), 403);
  assert.ok((await call(ada, "leaveCircle", {})).result);
  // A removed archipelago reads as refused, which does not reveal whether a code ever existed.
  assert.equal(await read(ada, `circles/${circleId}`), 403);
});

async function owner(path: string): Promise<any> {
  const response = await fetch(`${DOCS}/${path}`, { headers: { Authorization: "Bearer owner" } });
  return response.json();
}

test("a deleted account leaves no trace in the archipelago", async () => {
  const [ada, nar] = [await signUp(), await signUp()];
  await writeProfile(ada, profile);
  await writeProfile(nar, { ...profile, nickname: "nar" });
  const { circleId, code } = (await call(ada, "createCircle", { name: "Koy" })).result;
  await call(nar, "joinCircle", { code });
  assert.ok((await call(ada, "interact", { to: nar.uid, kind: "drop" })).result);
  assert.ok((await call(nar, "interact", { to: ada.uid, kind: "applause" })).result);

  await fetch(`${AUTH}/accounts:delete?key=fake`, {
    method: "POST", headers: { "Content-Type": "application/json" }, body: JSON.stringify({ idToken: nar.token }),
  });

  const involving = async () => {
    const all = ((await owner("interactions?pageSize=300")).documents ?? []) as any[];
    return all.filter((d) => [d.fields.from.stringValue, d.fields.to.stringValue].includes(nar.uid)).length;
  };
  for (let i = 0; i < 50 && (await involving()) > 0; i++) await new Promise((r) => setTimeout(r, 200));

  assert.equal(await involving(), 0);
  assert.equal((await owner(`profiles/${nar.uid}`)).error?.code, 404);
  const members = (await owner(`circles/${circleId}`)).fields.memberIds.arrayValue.values.map((v: any) => v.stringValue);
  assert.deepEqual(members, [ada.uid]);
});
