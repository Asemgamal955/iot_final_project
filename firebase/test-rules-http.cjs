// Run against the local Realtime Database emulator only.
const base = 'http://127.0.0.1:9009/';
const project = 'demo-smart-garage';
const ids = { user: 'Rt7qfJmcigcu983BbGayPwzhHD43', admin: 'VNNMaIoHyVejWzGaBXghWXQO2Zy2', device: 'SchIg3Ta3CYy8cBC31TTDSa3WC43' };
const b64 = value => Buffer.from(JSON.stringify(value)).toString('base64url');
function token(uid) {
  const now = Math.floor(Date.now() / 1000);
  return `${b64({alg:'none',type:'JWT'})}.${b64({iss:`https://securetoken.google.com/${project}`,aud:project,sub:uid,user_id:uid,iat:now,exp:now+3600,auth_time:now,firebase:{sign_in_provider:'custom'}})}.`;
}
async function check(name, who, method, path, data, allowed) {
  const query = new URLSearchParams({ns:`${project}-default-rtdb`});
  if (who) query.set('auth', token(ids[who]));
  const result = await fetch(`${base}${path}.json?${query}`, {
    method, headers: {'Content-Type':'application/json'},
    ...(data === undefined ? {} : {body: JSON.stringify(data)}),
  });
  if (result.ok !== allowed) throw new Error(`${name}: expected ${allowed ? 'allowed' : 'denied'}, got HTTP ${result.status}: ${await result.text()}`);
  console.log(`${name}: ${allowed ? 'allowed' : 'denied'} as expected`);
}
async function main() {
  await check('anonymous read', null, 'GET', 'devices', undefined, false);
  await check('user read', 'user', 'GET', 'devices', undefined, true);
  await check('user registers own push token', 'user', 'PUT', `pushTokens/${ids.user}/device1`, 'example-token', true);
  await check('admin registers own push token', 'admin', 'PUT', `pushTokens/${ids.admin}/device1`, 'admin-token', true);
  await check('user cannot read admin token', 'user', 'GET', `pushTokens/${ids.admin}/device1`, undefined, false);
  await check('user cannot write admin token', 'user', 'PUT', `pushTokens/${ids.admin}/device1`, 'forged', false);
  await check('device cannot register push token', 'device', 'PUT', `pushTokens/${ids.device}/device1`, 'forged', false);
  await check('invalid push token denied', 'user', 'PUT', `pushTokens/${ids.user}/device1`, 123, false);
  await check('user removes own token', 'user', 'DELETE', `pushTokens/${ids.user}/device1`, undefined, true);
  await check('user light control', 'user', 'PUT', 'devices/lighting_module/commands/light', true, false);
  await check('admin light control', 'admin', 'PUT', 'devices/lighting_module/commands/light', true, true);
  await check('invalid light control', 'admin', 'PUT', 'devices/lighting_module/commands/light', 'true', false);
  await check('device light control', 'device', 'PUT', 'devices/lighting_module/commands/light', true, false);
  await check('device parking update', 'device', 'PUT', 'devices/slots_module/sensors', {slot1:false,slot2:true,slot3:false}, true);
  await check('invalid parking update', 'device', 'PUT', 'devices/slots_module/sensors', {slot1:'false',slot2:true,slot3:false}, false);
  await check('device timestamp', 'device', 'PUT', 'devices/gate_module/status', {position:'open',lastSeen:{'.sv':'timestamp'}}, true);
  await check('valid gate distance', 'device', 'PUT', 'devices/gate_module/sensors', {distanceValid:true,distance:12.5}, true);
  await check('invalid gate distance', 'device', 'PUT', 'devices/gate_module/sensors', {distanceValid:true}, false);
  await check('valid missing distance', 'device', 'PUT', 'devices/gate_module/sensors', {distanceValid:false}, true);
  await check('admin threshold change', 'admin', 'PUT', 'devices/gate_module/settings/detectDistance', 20, true);
  await check('invalid threshold change', 'admin', 'PUT', 'devices/gate_module/settings/detectDistance', 999, false);
  await check('device threshold change', 'device', 'PUT', 'devices/gate_module/settings/detectDistance', 20, false);
  await check('device gas alert', 'device', 'PUT', 'devices/safety_module/sensors', {fireAlert:true}, true);
  await check('device light status', 'device', 'PUT', 'devices/lighting_module/status', {lightOn:true,lastSeen:{'.sv':'timestamp'}}, true);
  await check('device publishes motion', 'device', 'PUT', 'devices/lighting_module/status', {lightOn:true,motion:true,lastSeen:{'.sv':'timestamp'}}, true);
  await check('invalid motion rejected', 'device', 'PUT', 'devices/lighting_module/status', {lightOn:true,motion:'yes',lastSeen:{'.sv':'timestamp'}}, false);
  await check('device temperature status', 'device', 'PUT', 'devices/temperature_module/status', {valid:true,high:false,temperatureC:32.5,lastSeen:{'.sv':'timestamp'}}, true);
  await check('invalid temperature status', 'device', 'PUT', 'devices/temperature_module/status', {valid:true,high:false,lastSeen:{'.sv':'timestamp'}}, false);
  await check('admin sets temperature threshold', 'admin', 'PUT', 'devices/temperature_module/settings/thresholdC', 50, true);
  await check('temperature threshold below range denied', 'admin', 'PUT', 'devices/temperature_module/settings/thresholdC', 29, false);
  await check('temperature threshold above range denied', 'admin', 'PUT', 'devices/temperature_module/settings/thresholdC', 101, false);
  await check('user cannot set temperature threshold', 'user', 'PUT', 'devices/temperature_module/settings/thresholdC', 50, false);
  await check('valid gate request', 'admin', 'PUT', 'devices/gate_module/commands/openRequest', {id:'test-id',expiresAt:Date.now()+10000}, true);
  await check('expired gate request', 'admin', 'PUT', 'devices/gate_module/commands/openRequest', {id:'expired',expiresAt:Date.now()-1000}, false);
  await check('future gate request', 'admin', 'PUT', 'devices/gate_module/commands/openRequest', {id:'future',expiresAt:Date.now()+60000}, false);
  const manual = {id:'manual-test',action:'OPEN',expiresAt:Date.now()+10000};
  await check('admin opens and holds gate', 'admin', 'PUT', 'devices/gate_module/commands/manualRequest', manual, true);
  await check('admin requests gate close', 'admin', 'PUT', 'devices/gate_module/commands/manualRequest', {...manual,action:'CLOSE'}, true);
  await check('normal user cannot control gate', 'user', 'PUT', 'devices/gate_module/commands/manualRequest', manual, false);
  await check('device cannot create gate request', 'device', 'PUT', 'devices/gate_module/commands/manualRequest', manual, false);
  await check('invalid gate action is rejected', 'admin', 'PUT', 'devices/gate_module/commands/manualRequest', {...manual,action:'INVALID'}, false);
  await check('expired manual request is rejected', 'admin', 'PUT', 'devices/gate_module/commands/manualRequest', {...manual,expiresAt:Date.now()-1}, false);
  await check('device reports manual mode', 'device', 'PUT', 'devices/gate_module/status', {position:'open',manualHold:true,lastSeen:{'.sv':'timestamp'},lastCommandId:'manual-test',lastCommandResult:'opened'}, true);
  const sample = {time:{'.sv':'timestamp'},slot1:false,slot2:true,slot3:false,motion:true,gas:false,lightOn:true,gateOpen:false,distance:25,temperatureC:32.5};
  await check('device writes sensor history', 'device', 'PUT', 'history/samples/0', sample, true);
  await check('admin reads sensor history', 'admin', 'GET', 'history/samples', undefined, true);
  await check('user cannot read admin history', 'user', 'GET', 'history/samples', undefined, false);
  await check('device cannot write unbounded history', 'device', 'PUT', 'history/samples/120', sample, false);
  await check('admin cannot forge sensor history', 'admin', 'PUT', 'history/samples/1', sample, false);
  const schedule = {enabled:true,startMinute:1080,endMinute:360};
  await check('admin saves schedule', 'admin', 'PUT', 'schedules/lights', schedule, true);
  await check('device reads schedule', 'device', 'GET', 'schedules/lights', undefined, true);
  await check('user cannot write schedule', 'user', 'PUT', 'schedules/lights', schedule, false);
  await check('invalid schedule is rejected', 'admin', 'PUT', 'schedules/lights', {enabled:true,startMinute:100,endMinute:100}, false);
  await check('fractional time is rejected', 'admin', 'PUT', 'schedules/lights', {enabled:true,startMinute:100.5,endMinute:200}, false);
}
main().catch(error => { console.error(error); process.exitCode = 1; });
