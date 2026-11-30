/**
 * AWS Lambda Function for Text-to-Speech
 * Supports OpenAI and Gemini providers
 * Uses @rocketnew/llm-sdk for multi-provider support
 */

const { speech } = require('@rocketnew/llm-sdk');

function formatErrorResponse(error, provider) {
  const statusCode = error.statusCode || 500;
  const providerName = error.llmProvider || provider || 'Unknown';
  return {
    error: `${providerName.toUpperCase()} API error: ${statusCode}`,
    details: error.message || error.body || String(error),
  };
}

const handlerLogic = async (event, responseStream, context) => {
  const awslambda = globalThis.awslambda || global.awslambda;

  if (!awslambda || !awslambda.HttpResponseStream) {
    throw new Error('Streaming not supported in this environment');
  }

  const jsonMetadata = (statusCode) => ({
    statusCode,
    headers: { 'Content-Type': 'application/json' },
  });

  // Only allow POST requests
  if (event?.requestContext?.http?.method !== 'POST' && event?.httpMethod !== 'POST') {
    responseStream = awslambda.HttpResponseStream.from(responseStream, jsonMetadata(405));
    responseStream.write(JSON.stringify({
      error: 'Method not allowed: Use POST',
      details: 'This endpoint only accepts POST requests',
    }));
    responseStream.end();
    return;
  }

  let body = {};
  try {
    if (event.body) {
      body = typeof event.body === 'string' ? JSON.parse(event.body) : event.body;
    }
  } catch (e) {
    responseStream = awslambda.HttpResponseStream.from(responseStream, jsonMetadata(400));
    responseStream.write(JSON.stringify({
      error: 'Invalid request: JSON parsing failed',
      details: 'The request body must be valid JSON',
    }));
    responseStream.end();
    return;
  }

  const { provider, model, input, voice, parameters = {} } = body;
  let audio;

  try {
    const supportedProviders = ['OPEN_AI', 'GEMINI'];
    if (!provider || !supportedProviders.includes(provider)) {
      responseStream = awslambda.HttpResponseStream.from(responseStream, jsonMetadata(400));
      responseStream.write(JSON.stringify({
        error: `Unsupported provider: ${provider || 'none'}`,
        details: `Supported providers are: ${supportedProviders.join(', ')}`,
      }));
      responseStream.end();
      return;
    }

    let apiKey;
    if (provider === 'OPEN_AI') {
      apiKey = process.env.OPENAI_API_KEY;
    } else if (provider === 'GEMINI') {
      apiKey = process.env.GEMINI_API_KEY;
    }

    if (!apiKey) {
      responseStream = awslambda.HttpResponseStream.from(responseStream, jsonMetadata(400));
      responseStream.write(JSON.stringify({
        error: `${provider} API key is not configured`,
        details: 'The API key for this provider is missing in environment variables',
      }));
      responseStream.end();
      return;
    }

    if (!model || !input) {
      responseStream = awslambda.HttpResponseStream.from(responseStream, jsonMetadata(400));
      responseStream.write(JSON.stringify({
        error: 'Missing required fields: model, input',
        details: 'Request validation failed',
      }));
      responseStream.end();
      return;
    }

    audio = await speech({
      ...parameters,
      model,
      input,
      voice,
      api_key: apiKey,
    });

    const contentType = audio.headers.get('content-type') || 'audio/mpeg';

    responseStream = awslambda.HttpResponseStream.from(responseStream, {
      statusCode: 200,
      headers: { 'Content-Type': contentType },
    });

    for await (const chunk of audio.iterBytes()) {
      responseStream.write(chunk);
    }
    responseStream.end();
  } catch (error) {
    if (audio) {
      try { await audio.close(); } catch (_) { /* stream may already be drained */ }
    }
    const errorResponse = formatErrorResponse(error, provider);
    responseStream = awslambda.HttpResponseStream.from(
      responseStream,
      jsonMetadata(error.statusCode || 500)
    );
    responseStream.write(JSON.stringify(errorResponse));
    responseStream.end();
  }
};

const awslambdaGlobal = globalThis.awslambda || global.awslambda;

if (awslambdaGlobal && awslambdaGlobal.streamifyResponse) {
  exports.handler = awslambdaGlobal.streamifyResponse(handlerLogic);
} else {
  exports.handler = handlerLogic;
}
