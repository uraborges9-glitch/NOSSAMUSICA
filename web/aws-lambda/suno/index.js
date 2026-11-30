// Removed. AI generation is handled exclusively by the Ventura IA API.
exports.handler = async () => ({
  statusCode: 410,
  body: JSON.stringify({
    error: 'Removed. AI requests are handled exclusively by the Ventura IA API.',
  }),
});
