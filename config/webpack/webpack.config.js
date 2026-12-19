const { generateWebpackConfig } = require('shakapacker')
const webpack = require('webpack')

const webpackConfig = generateWebpackConfig({
  resolve: {
    extensions: ['.scss', '.css']
  },
  plugins: [
    new webpack.ProvidePlugin({
      $: 'jquery',
      jQuery: 'jquery',
      Popper: ['popper.js', 'default']
    })
  ]
})

// admin-lte の scss は ~bootstrap を同梱の Bootstrap 4 として読む必要があり、webpacker 5 と同じ legacy API でしか解決できない
webpackConfig.module.rules
  .flatMap((rule) => rule.use || [])
  .filter((loader) => typeof loader === 'object' && String(loader.loader).includes('sass-loader'))
  .forEach((loader) => {
    loader.options = { ...loader.options, api: 'legacy', sassOptions: { quietDeps: true } }
  })

module.exports = webpackConfig
