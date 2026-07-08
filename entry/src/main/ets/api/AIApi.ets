// api/AIApi.ets
// AI 聊天(SSE 流式响应)
import { HeepService } from '../net/HeepService';
import { QueryMap } from '../net/HttpTypes';

export class AIApi {
  private httpService = HeepService.getInstance();

  /**
   * 与 AI 进行流式聊天
   */
  async chatStream(
    message: string,
    memoryId: number | null,
    onDelta: (text: string) => void,
    onDone?: (fullText: string) => void
  ): Promise<string> {
    let full = '';
    const q = new QueryMap();
    q.set('memoryId', memoryId === null ? '' : String(memoryId));
    q.set('message', message);
    await this.httpService.sseStream(
      '/ai/chat',
      q,
      (chunk) => {
        if (chunk.data === '[DONE]') {
          return;
        }
        full += chunk.data;
        onDelta(chunk.data);
      },
      () => {
        if (onDone) onDone(full);
      }
    );
    return full;
  }
}
