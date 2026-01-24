import http from '@ohos.net.http';
import { DatabaseManager } from '../database/DatabaseManager';
import { L, AppSettings } from '../services/AppSettings';

interface Message {
  role: string;
  content: string;
}

interface OpenAIRequest {
  model: string;
  messages: Message[];
  max_tokens: number;
  temperature: number;
}

interface ChatMessage {
  content?: string;
}

interface OpenAIChoice {
  message?: ChatMessage;
}

interface OpenAIResponse {
  choices?: OpenAIChoice[];
}

export class GeminiService {
  private static readonly API_URL = 'https://api.openai.com/v1/chat/completions';
  private static readonly MODEL = 'gpt-3.5-turbo';

  public async generateSummary(content: string): Promise<string> {
    const apiKey = await DatabaseManager.getInstance().getSetting('gemini_api_key');
    if (!apiKey) {
      return L('check_api_key');
    }

    // Get current language from AppSettings
    const currentLanguage = AppSettings.getInstance().currentLanguage;

    // Create language-specific prompt
    const prompt = this.getLanguageSpecificPrompt(content, currentLanguage);

    const requestData: OpenAIRequest = {
      model: GeminiService.MODEL,
      messages: [{
        role: "user",
        content: prompt
      }],
      max_tokens: 500,
      temperature: 0.7
    };

    try {
      const httpRequest = http.createHttp();
      const response = await httpRequest.request(
        GeminiService.API_URL,
        {
          method: http.RequestMethod.POST,
          header: {
            'Content-Type': 'application/json',
            'Authorization': `Bearer ${apiKey}`
          },
          extraData: JSON.stringify(requestData),
          readTimeout: 30000,
          connectTimeout: 30000
        }
      );

      if (response.responseCode === 200) {
        const result = JSON.parse(response.result as string) as OpenAIResponse;
        if (result.choices && result.choices.length > 0 &&
            result.choices[0].message &&
            result.choices[0].message.content) {
           return result.choices[0].message.content;
        } else {
           console.error('[OpenAI] Invalid response format:', JSON.stringify(result));
           return L('failed_summary');
        }
      } else {
        console.error(`[OpenAI] HTTP Error: ${response.responseCode}`, response.result);
        return `${L('failed_summary')} (Code: ${response.responseCode})`;
      }
    } catch (e) {
      console.error('[OpenAI] Request failed:', e);
      return L('failed_summary') + " " + (e.message || "");
    }
  }

  private getLanguageSpecificPrompt(content: string, language: string): string {
    const limitedContent = content.substring(0, 10000); // Limit to avoid token limits

    if (language === 'zh') {
      // Chinese prompt
      return `你是一个有帮助的助手。请清楚而简洁地总结以下论坛讨论内容。
识别主要话题、提出的关键论点或要点，以及适用情况下的总体情感。

内容：
${limitedContent}`;
    } else {
      // English prompt (default)
      return `You are a helpful assistant. Please summarize the following forum discussion clearly and concisely.
Identify the main topic, key arguments or points made, and the general sentiment if applicable.

Content:
${limitedContent}`;
    }
  }
}
