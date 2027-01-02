const { chdirTestApp, resetEnv } = require("../../helpers")

const rootPath = process.cwd()
chdirTestApp()

jest.mock("../../../package/utils/helpers", () => {
  const original = jest.requireActual("../../../package/utils/helpers")
  const moduleExists = () => false
  return {
    ...original,
    moduleExists
  }
})

describe("Development specific config", () => {
  beforeEach(() => {
    jest.resetModules()
    resetEnv()
    process.env.NODE_ENV = "development"
  })
  afterAll(() => process.chdir(rootPath))

  describe("with config.useContentHash = true", () => {
    test("sets filename to use contentHash", () => {
      const config = require("../../../package/config")
      config.useContentHash = true
      const environmentConfig = require("../../../package/environments/development")

      expect(environmentConfig.output.filename).toBe(
        "js/[name]-[contenthash].js"
      )
      expect(environmentConfig.output.chunkFilename).toBe(
        "js/[name]-[contenthash].chunk.js"
      )
    })
  })

  describe("with config.useContentHash = false", () => {
    test("sets filename without using contentHash", () => {
      const config = require("../../../package/config")
      config.useContentHash = false
      const environmentConfig = require("../../../package/environments/development")

      expect(environmentConfig.output.filename).toBe("js/[name].js")
      expect(environmentConfig.output.chunkFilename).toBe("js/[name].chunk.js")
    })
  })

  describe("with unset config.useContentHash", () => {
    test("sets filename without using contentHash", () => {
      const config = require("../../../package/config")
      delete config.useContentHash
      const environmentConfig = require("../../../package/environments/development")

      expect(environmentConfig.output.filename).toBe("js/[name].js")
      expect(environmentConfig.output.chunkFilename).toBe("js/[name].chunk.js")
    })
  })

  describe("devServer configuration when WEBPACK_SERVE is true", () => {
    beforeEach(() => {
      process.env.RAILS_ENV = "development"
      process.env.WEBPACK_SERVE = "true"
    })

    test("defaults liveReload to true with static: false and watch_files when hmr is true", () => {
      const devServer = require("../../../package/dev_server")
      devServer.hmr = true
      devServer.watch_files = ["app/views/**/*"]
      const environmentConfig = require("../../../package/environments/development")

      expect(environmentConfig.devServer.hot).toBe(true)
      expect(environmentConfig.devServer.liveReload).toBe(true)
      expect(environmentConfig.devServer.static).toBe(false)
      expect(environmentConfig.devServer.watchFiles).toStrictEqual([
        "app/views/**/*"
      ])
    })

    test("defaults liveReload to true with static: false and watch_files when hmr is false", () => {
      const devServer = require("../../../package/dev_server")
      devServer.hmr = false
      devServer.watch_files = ["app/views/**/*"]
      const environmentConfig = require("../../../package/environments/development")

      expect(environmentConfig.devServer.hot).toBe(false)
      expect(environmentConfig.devServer.liveReload).toBe(true)
      expect(environmentConfig.devServer.static).toBe(false)
      expect(environmentConfig.devServer.watchFiles).toStrictEqual([
        "app/views/**/*"
      ])
    })

    test("preserves explicit live_reload: false in webpack devServer config", () => {
      const devServer = require("../../../package/dev_server")
      devServer.hmr = true
      devServer.live_reload = false
      const environmentConfig = require("../../../package/environments/development")

      expect(environmentConfig.devServer.hot).toBe(true)
      expect(environmentConfig.devServer.liveReload).toBe(false)
    })
  })
})
