'use strict';
const { initializeApp } = require('firebase-admin/app');
const { getDatabase } = require('firebase-admin/database');
const { getMessaging } = require('firebase-admin/messaging');
const { onValueWritten } = require('firebase-functions/v2/database');
const { shouldNotify } = require('./alert_logic');

initializeApp();

exports.sendGasAlert = onValueWritten({
  ref: '/devices/safety_module/sensors/fireAlert',
  instance: 'iot-final-project-c7cba-default-rtdb',
  region: 'europe-west1',
}, async (event) => {
  if (!shouldNotify(event.data.before.val(), event.data.after.val())) return;
  const tokensSnapshot = await getDatabase().ref('pushTokens').get();
  const entries = [];
  tokensSnapshot.forEach((user) => user.forEach((item) => {
    if (typeof item.val() === 'string') entries.push({ ref: item.ref, token: item.val() });
  }));
  for (let i = 0; i < entries.length; i += 500) {
    const batch = entries.slice(i, i + 500);
    const result = await getMessaging().sendEachForMulticast({
      tokens: batch.map((entry) => entry.token),
      notification: { title: 'Smart Garage alert', body: 'Gas or smoke detected. Check the garage.' },
      android: { priority: 'high' },
    });
    await Promise.all(result.responses.map(async (response, index) => {
      const code = response.error?.code;
      if (code === 'messaging/registration-token-not-registered' || code === 'messaging/invalid-registration-token') {
        const entry = batch[index];
        await entry.ref.transaction((current) => current === entry.token ? null : undefined);
      } else if (!response.success) {
        console.error('FCM delivery failed:', code);
      }
    }));
  }
});
