import unittest
from prepare_https import render_caddy


class HttpsConfigurationTests(unittest.TestCase):
    def test_root_and_nested_prefix_preserve_api_path(self):
        for prefix in ('', '/tienda', '/comercio/v2'):
            result=render_caddy('api.zapateria.example','admin@example.test',prefix)
            self.assertIn('api.zapateria.example {',result)
            self.assertIn('path '+prefix+'/api/*',result)
            self.assertNotIn('handle_path',result)
            self.assertIn('reverse_proxy 127.0.0.1:5080',result)
            self.assertNotIn('tls internal',result)
            self.assertNotIn('8069',result)
            self.assertNotIn('5432',result)

    def test_domain_must_be_a_hostname_without_injected_configuration(self):
        for domain in ('localhost','127.0.0.1','https://shop.example','*.example.com','shop.example\n{ respond hi }','-shop.example','shop..example'):
            with self.subTest(domain=domain), self.assertRaises(ValueError):
                render_caddy(domain,'admin@example.test','')

    def test_prefix_and_contact_reject_configuration_injection(self):
        for prefix in ('/','/a/','/a//b','/../a','/a?x=1','/a\nb'):
            with self.assertRaises(ValueError):
                render_caddy('api.example.com','admin@example.test',prefix)
        with self.assertRaises(ValueError):
            render_caddy('api.example.com','a@example.test\nadmin off','')


if __name__=='__main__':
    unittest.main()
