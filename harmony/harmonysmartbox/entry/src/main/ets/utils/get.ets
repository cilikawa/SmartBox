import http from '@ohos.net.http';

// 定义数据接口
export interface IdentifierData {
  identifier: string;
  dataType: string;
  lastValue: string | number;
  lastUpdate: string;
}

export interface ApiResponse {
  success: boolean;
  identifiers: IdentifierData[];
  count: number;
  message: string;
}

// 统计类型接口
export interface DataStats {
  total: number;
  types: DataTypeCount[];
}
export interface DataTypeCount {
  type: string;
  count: number;
}

// HTTP请求工具类
export class HttpUtils {
  private static readonly BASE_URL: string = 'http://duanbowen666.cn:3000/api/identifiers';
  private static readonly PARAMS: string = '?id=root&password=92076c92decfd6312505c0bd232cb3f065101702';

  /**
   * 获取云端数据
   */
  static async getCloudData(): Promise<IdentifierData[]> {
    try {
      const httpRequest = http.createHttp();
      // 设置请求选项
      const options: http.HttpRequestOptions = {
        method: http.RequestMethod.GET,
        header: {
          'Content-Type': 'application/json',
          'User-Agent': 'HarmonyOS SmartBox App'
        },
        connectTimeout: 10000,
        readTimeout: 10000,
        usingCache: false
      };
      const response = await httpRequest.request(
        HttpUtils.BASE_URL + HttpUtils.PARAMS,
        options
      );
      httpRequest.destroy();
      if (response.responseCode === 200) {
        const responseText: string = response.result.toString();
        const data: ApiResponse = JSON.parse(responseText);
        if (data.success) {
          return data.identifiers;
        } else {
          throw new Error('API错误: ' + data.message);
        }
      } else {
        throw new Error('HTTP错误: ' + response.responseCode);
      }
    } catch (error) {
      let msg = '';
      if (typeof error === 'object' && error !== null) {
        let errObj = error as Error;
        if (errObj.message !== undefined) {
          msg = errObj.message;
        } else {
          msg = JSON.stringify(error);
        }
      } else {
        msg = String(error);
      }
      throw new Error('请求异常: ' + msg);
    }
  }

  /**
   * 格式化显示数据
   */
  static formatDisplayData(data: IdentifierData[]): string {
    return data.map((item: IdentifierData) => `${item.identifier}: ${item.lastValue}`).join('\n');
  }

  /**
   * 获取数据统计信息
   */
  static getDataStats(data: IdentifierData[]): DataStats {
    let types: DataTypeCount[] = [];
    for (let i = 0; i < data.length; i++) {
      let found = false;
      for (let j = 0; j < types.length; j++) {
        if (types[j].type === data[i].dataType) {
          types[j].count++;
          found = true;
          break;
        }
      }
      if (!found) {
        types.push({ type: data[i].dataType, count: 1 });
      }
    }
    return {
      total: data.length,
      types: types
    };
  }
}
