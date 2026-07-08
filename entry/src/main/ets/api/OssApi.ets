// api/OssApi.ets
// 文件上传 / 删除(OSS)
import { HeepService } from '../net/HeepService';
import { NetMethod, ReqOptWithQuery, QueryMap } from '../net/HttpTypes';
import { fileIo } from '@kit.CoreFileKit';
import { common } from '@kit.AbilityKit';

export class OssApi {
  private httpService = HeepService.getInstance();

  /**
   * 上传本地文件到 OSS
   */
  async uploadFile(fileUri: string, directory: string = 'default'): Promise<string> {
    const ctx = AppStorage.get<common.UIAbilityContext>('global_context');
    if (!ctx) {
      throw new Error('UIAbilityContext is missing in AppStorage');
    }

    const filePath = fileUri.replace('file://', '');
    const file = fileIo.openSync(filePath, fileIo.OpenMode.READ_ONLY);
    try {
      const stat = fileIo.statSync(filePath);
      const buf = new ArrayBuffer(stat.size);
      const readLen = fileIo.readSync(file.fd, buf);
      const fileData = buf.slice(0, readLen);
      const fileName = filePath.substring(filePath.lastIndexOf('/') + 1);
      const fields = new QueryMap(); fields.set('directory', directory);
      return await this.httpService.upload<string>(
        '/oss/upload',
        fileData,
        fileName,
        fields
      );
    } finally {
      fileIo.closeSync(file.fd);
    }
  }

  /**
   * 上传 ArrayBuffer
   */
  uploadBuffer(
    buffer: ArrayBuffer,
    fileName: string,
    directory: string = 'default'
  ): Promise<string> {
    const fields = new QueryMap(); fields.set('directory', directory);
    return this.httpService.upload<string>(
      '/oss/upload',
      buffer,
      fileName,
      fields
    );
  }

  /** 删除 OSS 文件(管理端) */
  deleteFile(fileUrl: string): Promise<null> {
    const q = new QueryMap(); q.set('fileUrl', fileUrl);
    return this.httpService.request<null, null>(
      '/oss/delete',
      NetMethod.Delete,
      null,
      new ReqOptWithQuery(q)
    );
  }
}
