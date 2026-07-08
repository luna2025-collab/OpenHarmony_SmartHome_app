// api/UserApi.ets
import { HeepService } from '../net/HeepService';
import { NetMethod, ReqOptWithQuery, QueryMap } from '../net/HttpTypes';
import { UserVO, UserLoginInfo, UserUpdateDTO, HomeVO, HomeDTO, PageResult } from './ApiTypes';

export type { HomeVO } from './ApiTypes';
export interface HomeItem {
  id: number;
  name: string;
  address: string;
  role: string;
  createTime: string;
}

interface LoginBody {
  account: string;
  password: string;
}

interface RegisterBody {
  username: string;
  phone: string;
  password: string;
}

// 兼容旧代码中的字段
function mapHome(h: HomeVO): HomeItem {
  const item: HomeItem = {
    id: h.id,
    name: h.name,
    address: h.address,
    role: h.role,
    createTime: h.createTime
  };
  return item;
}

export class UserApi {
  private httpService = HeepService.getInstance();

  /** 用户登录 */
  login(account: string, password: string): Promise<UserLoginInfo> {
    const params: LoginBody = { account, password };
    return this.httpService.request<LoginBody, UserLoginInfo>(
      '/users/login',
      NetMethod.Post,
      params
    );
  }

  /** 用户注册 */
  register(username: string, phone: string, password: string): Promise<null> {
    const params: RegisterBody = { username, phone, password };
    return this.httpService.request<RegisterBody, null>(
      '/users/register',
      NetMethod.Post,
      params
    );
  }

  /** 退出登录 */
  logout(): Promise<string> {
    return this.httpService.request<null, string>('/users/logout', NetMethod.Post, null);
  }

  /** 获取当前用户信息 */
  getMyProfile(): Promise<UserVO> {
    return this.httpService.request<null, UserVO>('/users/me', NetMethod.Get, null);
  }

  /** 修改当前用户信息 */
  updateMyProfile(dto: UserUpdateDTO): Promise<null> {
    return this.httpService.request<UserUpdateDTO, null>(
      '/users/me',
      NetMethod.Put,
      dto
    );
  }

  /** 查询我创建的家庭(适配旧类型) */
  async getMyHomes(): Promise<HomeItem[]> {
    const list = await this.httpService.request<null, HomeVO[]>(
      '/homes/me',
      NetMethod.Get,
      null
    );
    const result: HomeItem[] = [];
    if (list) {
      for (let i = 0; i < list.length; i++) {
        result.push(mapHome(list[i]));
      }
    }
    return result;
  }

  /** 查询我加入的家庭 */
  async getJoinedHomes(): Promise<HomeItem[]> {
    const list = await this.httpService.request<null, HomeVO[]>(
      '/homes/joined',
      NetMethod.Get,
      null
    );
    const result: HomeItem[] = [];
    if (list) {
      for (let i = 0; i < list.length; i++) {
        result.push(mapHome(list[i]));
      }
    }
    return result;
  }

  /** 查询家庭详情 */
  async getHomeDetail(id: number): Promise<HomeItem> {
    const data = await this.httpService.request<null, HomeVO>(
      `/homes/${id}`,
      NetMethod.Get,
      null
    );
    return mapHome(data);
  }

  /** 更新家庭信息 */
  updateHome(id: number, name?: string, address?: string): Promise<null> {
    const body: HomeDTO = {};
    if (name !== undefined) { body.name = name; }
    if (address !== undefined) { body.address = address; }
    return this.httpService.request<HomeDTO, null>(
      `/homes/${id}`,
      NetMethod.Put,
      body
    );
  }

  /** 删除家庭 */
  deleteHome(id: number): Promise<null> {
    return this.httpService.request<null, null>(
      `/homes/${id}`,
      NetMethod.Delete,
      null
    );
  }

  /** 管理员:用户分页 */
  pageUsers(page: number = 1, pageSize: number = 10, username?: string): Promise<PageResult<UserVO>> {
    const q = new QueryMap();
    q.set('page', page);
    q.set('pageSize', pageSize);
    if (username !== undefined && username !== '') q.set('username', username);
    return this.httpService.request<null, PageResult<UserVO>>(
      '/users/page',
      NetMethod.Get,
      null,
      new ReqOptWithQuery(q)
    );
  }
}
