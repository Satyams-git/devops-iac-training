output "blog_url" {
  value = module.blog.url
}

# A module with for_each is a map of module instances
output "shop_urls" {
  value = { for k, m in module.shop : k => m.url }
}
