import { http } from '@kit.NetworkKit'

/**
 * 天气信息返回结构
 */
export interface WeatherResult {
  city: string
  temperature: number       // 当前温度(°C)
  condition: string          // 中文天气描述
  humidity: number           // 湿度(%)
  windSpeed: number          // 风速(km/h)
  feelsLike: number          // 体感温度(°C)
  weatherCode: number        // 原始WMO天气码
}

interface GeoLocation {
  lat: number
  lon: number
}

/**
 * 默认城市 → 经纬度映射表
 * 使用 Open-Meteo Geocoding API 的备用方案
 */
const CITY_COORDS: Record<string, GeoLocation> = {
  '北京': { lat: 39.90, lon: 116.41 },
  '上海': { lat: 31.23, lon: 121.47 },
  '广州': { lat: 23.13, lon: 113.26 },
  '深圳': { lat: 22.54, lon: 114.06 },
  '杭州': { lat: 30.25, lon: 120.17 },
  '成都': { lat: 30.57, lon: 104.07 },
  '武汉': { lat: 30.59, lon: 114.30 },
  '南京': { lat: 32.06, lon: 118.80 },
  '西安': { lat: 34.26, lon: 108.94 },
  '重庆': { lat: 29.56, lon: 106.55 }
}

// ---- WMO Weather Codes → 中文映射 ----
const WMO_CONDITION_MAP: Record<number, string> = {
  0: '晴', 1: '晴', 2: '多云', 3: '多云',
  45: '雾', 48: '雾凇',
  51: '小雨', 53: '小雨', 55: '中雨',
  61: '雨', 63: '中雨', 65: '大雨',
  71: '雪', 73: '中雪', 75: '大雪',
  80: '阵雨', 81: '阵雨', 82: '大阵雨',
  85: '阵雪', 86: '大阵雪',
  95: '雷阵雨', 96: '雷阵雨(冰雹)', 99: '雷阵雨(冰雹)'
}

export class WeatherService {
  private static readonly BASE_URL = 'https://api.open-meteo.com/v1/forecast'

  /**
   * 根据经纬度获取天气（用于真机定位）
   * @param latitude 纬度
   * @param longitude 经度
   * @returns WeatherResult 或 null
   */
  static async fetchWeatherByCoords(latitude: number, longitude: number): Promise<WeatherResult | null> {
    const url =
      `${WeatherService.BASE_URL}?latitude=${latitude.toFixed(4)}&longitude=${longitude.toFixed(4)}` +
      `&current_weather=true&hourly=relativehumidity_2m&forecast_hours=1&timezone=Asia/Shanghai`

    const httpRequest: http.HttpRequest = http.createHttp()

    try {
      const resp: http.HttpResponse = await httpRequest.request(url, {
        method: http.RequestMethod.GET,
        expectDataType: http.HttpDataType.STRING,
        connectTimeout: 10000,
        readTimeout: 10000
      })

      if (resp.responseCode !== 200) {
        console.error(`WeatherService: HTTP ${resp.responseCode}`)
        return null
      }

      const data: Object = JSON.parse(resp.result as string)
      // 坐标定位时 city 显示经纬度近似值
      const cityLabel = `${latitude.toFixed(2)}°N, ${longitude.toFixed(2)}°E`
      return WeatherService.parseResponse(cityLabel, data)
    } catch (err) {
      console.error(`WeatherService: 坐标请求失败 - ${JSON.stringify(err)}`)
      return null
    } finally {
      httpRequest.destroy()
    }
  }

  /**
   * 根据城市名获取天气
   * @param city 城市名（中文，默认"杭州"）
   * @returns WeatherResult 或 null（失败时）
   */
  static async fetchWeather(city: string = '杭州'): Promise<WeatherResult | null> {
    const coords: GeoLocation | undefined = CITY_COORDS[city]
    if (!coords) {
      console.error(`WeatherService: 未找到城市"${city}"的坐标`)
      return null
    }

    const url =
      `${WeatherService.BASE_URL}?latitude=${coords.lat}&longitude=${coords.lon}` +
      `&current_weather=true&hourly=relativehumidity_2m&forecast_hours=1&timezone=Asia/Shanghai`

    const httpRequest: http.HttpRequest = http.createHttp()

    try {
      const resp: http.HttpResponse = await httpRequest.request(url, {
        method: http.RequestMethod.GET,
        expectDataType: http.HttpDataType.STRING,
        connectTimeout: 10000,
        readTimeout: 10000
      })

      if (resp.responseCode !== 200) {
        console.error(`WeatherService: HTTP ${resp.responseCode}`)
        return null
      }

      const data: Object = JSON.parse(resp.result as string)
      return WeatherService.parseResponse(city, data)
    } catch (err) {
      console.error(`WeatherService: 请求失败 - ${JSON.stringify(err)}`)
      return null
    } finally {
      httpRequest.destroy()
    }
  }

  private static parseResponse(city: string, data: Object): WeatherResult | null {
    try {
      const obj = data as Record<string, Object>
      const currentWeather = obj['current_weather'] as Record<string, Object>
      const hourly = obj['hourly'] as Record<string, Object>

      const temp: number = currentWeather['temperature'] as number
      const wind: number = currentWeather['windspeed'] as number
      const code: number = currentWeather['weathercode'] as number
      const humidityArr = hourly['relativehumidity_2m'] as number[]
      const humidity: number = humidityArr && humidityArr.length > 0 ? humidityArr[0] : 0

      const condition: string = WMO_CONDITION_MAP[code] ?? '多云'
      // 体感温度简易估算（风冷效应）
      const feelsLike: number = Math.round(temp - (wind > 20 ? (wind - 20) * 0.3 : 0))

      return {
        city: city,
        temperature: Math.round(temp),
        condition: condition,
        humidity: Math.round(humidity),
        windSpeed: Math.round(wind),
        feelsLike: feelsLike,
        weatherCode: code
      }
    } catch (e) {
      console.error(`WeatherService: 解析失败 - ${JSON.stringify(e)}`)
      return null
    }
  }
}
