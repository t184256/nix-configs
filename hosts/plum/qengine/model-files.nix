# Generated: file manifests for the Qwen4-35B-A3B checkpoints served by
# hosts/plum/qengine. Every entry is a plain filename -> SRI hash; the module
# bind-mounts each fetched file into the model directory rather than copying
# the tree, so the store holds one copy.
#
#   checkpoint B: bpx03/Qwen4-35B-A3B-INT4-DenseINT4-QEngine (main)
#                 INT4 group-128 GPTQ routed experts + shared expert,
#                 INT4 dense layers, MTP head, INT8 n-gram table.
#   drafter:      RadixArk/Qwen4-35B-A3B-Dflash2 (main), BF16, 5 layers.
#
# LFS entries are the repo's own xet/lfs oids (= sha256 of contents);
# the small config files were hashed from their downloaded bytes.

{
  qwen4 = {
    "base.safetensors" = "sha256-n6S9s5JkGXG03CC4H6+J/36G5m2TkqmSjD675C7zV3k=";
    "expert_prior.bin" = "sha256-rsaCW/Yxl9Nsh665yOjYmV1htxTWjM3fewuONw8nnjE=";
    "experts-00.safetensors" = "sha256-GNnqk7rvH5l7f+NKTHQllPh5uwqcz/2fMI4MfFTB3hQ=";
    "experts-01.safetensors" = "sha256-EfhY4atg7FN6i9qHD0yZ5szRAVlsDbeDjHEpc7ciPDw=";
    "experts-02.safetensors" = "sha256-wjroiKz/KNWtNLEsGRb5A8cDpbm9+nEJTGv+Ej5iruw=";
    "experts-03.safetensors" = "sha256-pd/H4+Mo92861SL3ZwQHkaMMmDvMnrZKquvLbBZcO5k=";
    "experts-04.safetensors" = "sha256-0hucw5vKTFNBGvusyLviA7Zkw8GW8sxaVpjiuJtXzgI=";
    "experts-05.safetensors" = "sha256-Yr0SPdJE09SrLcccLVb/eEj2Cp/KYQ14c7U+8Aovdtg=";
    "experts-06.safetensors" = "sha256-HzXyiTtv32JxBu0QUJ9zeqKc/Axb34zbAPu7wisJyz0=";
    "experts-07.safetensors" = "sha256-hA916ZKLMxWWK9YnY18zDknyHhaeNDr4R7kFcBwWT24=";
    "experts-08.safetensors" = "sha256-Tz7AhaDBRwJF/tD6E7wevngZN37/OwrUiIk+TJKskAw=";
    "experts-09.safetensors" = "sha256-zFC3G3Ip8XqVzg5msByDvZ1pkbN7p5RnLouK2toy6ow=";
    "experts-10.safetensors" = "sha256-AbW7HFI+6pw1+45r0qjZeCT+xAJfGbu6p/alXsj4Vas=";
    "experts-11.safetensors" = "sha256-snyhC1Wma/u42JS9zcIZXR+1x5vnNreDJymz9ARtTWg=";
    "experts-12.safetensors" = "sha256-tnOsiNh3pp66HpK8OEulyvPUoqK0CILSvSqUuFWypuQ=";
    "experts-13.safetensors" = "sha256-8/yvkRekylox2hVfp11HkRML28cp7q9HGzU10UtGRlM=";
    "experts-14.safetensors" = "sha256-gFsIat7BaxZNSMokrqpJmQGEk7OwmnJ2peIGNDSWGLs=";
    "experts-15.safetensors" = "sha256-sXMLJn8fFLHmin3G/fzLTaLqLpVVt6in2jlkWYRXSrk=";
    "experts-16.safetensors" = "sha256-TIN4VyY4ruoHiU2QgDHo/ojmHAKWb2j7o578cECIzfY=";
    "experts-17.safetensors" = "sha256-sFkEew19CjfN2Cs7KRodDP75DBKftDg+86n4fw3t58s=";
    "experts-18.safetensors" = "sha256-geF6zkP5WVSF1WY50Kp9razqHAwdpVKJjJGG4YrsZFU=";
    "experts-19.safetensors" = "sha256-4oA/rYNyBr6xaTMqyi2oVPwh2EKgY1GlIDSislLkrcA=";
    "experts-20.safetensors" = "sha256-rbjlvE8qz4FSPgReHwbPfrmMTUriChVm8E8rOSxw2vs=";
    "experts-21.safetensors" = "sha256-0Q8L0vK9UZ6/qRpJE4/wWecN83/6JkAbMEI+h50kpBE=";
    "experts-22.safetensors" = "sha256-X/TBUPcGkCkpevFKvMhWGWuz98HxiEU4wKHyUKcKK0s=";
    "experts-23.safetensors" = "sha256-UnF4i4dNLwr2HLtutRGvRw6kLXREUIKvOfqDDKNChyg=";
    "experts-24.safetensors" = "sha256-5+8CcxBSV6nqWPAY1dRsV0m+aiy1jqSn5r8YB2NFjOs=";
    "experts-25.safetensors" = "sha256-fJuuqUKdNHr8yms2iLh0+ZexbVVU8kPVf8GTR0sYBDg=";
    "experts-26.safetensors" = "sha256-hGyBIMx7mXi6wur9UqwDKPtZ4cRDdOjGBKRYwmXUY6s=";
    "experts-27.safetensors" = "sha256-KzOPRQnjqJnlGydSgp9Is/17UwJPbtJ+jsFE2Zy7N4o=";
    "experts-28.safetensors" = "sha256-g/xu4uXy+OyKRmZfSFaRx/zDZBzjKQlZI75OM6H55SM=";
    "experts-29.safetensors" = "sha256-s7yxnNh0PaYFb4JjPfQi4KuPhIlykuKZH1fri1pm2S0=";
    "experts-30.safetensors" = "sha256-E9QGUC5Xs4YCH21kuLReYB/SYSqRTHu9d4eXXTGliNo=";
    "experts-31.safetensors" = "sha256-8m5D3oTvW67L9kstlPX6fGcnIYddWo5juLqWQxkiWT8=";
    "experts-32.safetensors" = "sha256-w9vNgD4h1t0bmPfHckvARRzS1+7S5kPzE7lNCPEpIzw=";
    "experts-33.safetensors" = "sha256-DomTRpmxGJSc8u/i5EOfzCWCrFjQbq67AERzcguHDL8=";
    "experts-34.safetensors" = "sha256-kKTOXdjemGHqIxUH8GBisYegNS2RTW1L613ntRjk+3Q=";
    "experts-35.safetensors" = "sha256-RL3duAIC7Nm3JN1F3m7z0MaPWZEMz/Wo1f5NDRO3nP8=";
    "experts-36.safetensors" = "sha256-5SZvijHvhzZdjhNRxUxTyAyxTYZfR4/25xODKBe4kBg=";
    "experts-37.safetensors" = "sha256-ZT2MKxaFiJw+cS+TQ/hSIzjMhQAZ7WjB9Z3JL5rAKpk=";
    "experts-38.safetensors" = "sha256-E24X9dplDYkBFqEjbWQqDH3JQsdgwby/GIea6MikFEw=";
    "experts-39.safetensors" = "sha256-++2Fq7F9s6YlBKzJIkT+/y71azFNnxXf5I5WLqCnE88=";
    "layer-00.safetensors" = "sha256-6atYKawSI3rSn9j2I6hppysGL9CVtJWm8JUwR3fTrUU=";
    "layer-01.safetensors" = "sha256-GbKDAeKsZDCo2nFgWzj7+x+hz54rZztYEB58FdH7Cas=";
    "layer-02.safetensors" = "sha256-tZKfqPzDrizFVYIFmnIOG3sSP9OQXGysOMz2hBL9Q2g=";
    "layer-03.safetensors" = "sha256-ViDMPn6lrNQ5680NV88qIZ6fkc8JIqQo8lgZQamMvqk=";
    "layer-04.safetensors" = "sha256-xtTKocmq5lHNK4lfd22Og7x2UGHHAf6Bubsl284GG3I=";
    "layer-05.safetensors" = "sha256-pId9GZ4HR1z3hKze8KAKf6yxelHwfoHs+pNZwZbxao0=";
    "layer-06.safetensors" = "sha256-e8blVS5WeCqT7hewt4ZeUjmAUtW9rKWMT10pQykm2Os=";
    "layer-07.safetensors" = "sha256-Y85p0qv6XDu3W7jITmd5UiP6GnMUdLulqU0z7VcUGyo=";
    "layer-08.safetensors" = "sha256-yn9QVla9KmUngY3xCPJzTwQk/Pumm0HlWWhRFnVnmqM=";
    "layer-09.safetensors" = "sha256-Q3bdA3G9IF4WfOL2lbWEx1vBm33tV3Kvhn5PNT6ZKrk=";
    "layer-10.safetensors" = "sha256-rKPGquTS7Cg3EZxh95DdGZhH79/dCLjHndWkPbFqrHk=";
    "layer-11.safetensors" = "sha256-n1khBYgZjMzAzF7NG40/dE102wdSsGQoEa3RbMMrARo=";
    "layer-12.safetensors" = "sha256-ZcK7qfF4b7E9HyV3lpa6uuIpp/sGUaRcI9ByuL/bRus=";
    "layer-13.safetensors" = "sha256-qBFHwSDIB5pOdp6IHqdmLcckpuDTQ+17xXOGydozK/0=";
    "layer-14.safetensors" = "sha256-3bzWiyg7gtXhrhcu5GUFVk6XXpyE+v4dY07nmNgLWh4=";
    "layer-15.safetensors" = "sha256-pzZMp0q9YdcIxwW1prue+fBlCUas6MfwiUwHL1oN6Ss=";
    "layer-16.safetensors" = "sha256-aRTGMzLw/kWqoVUOISpfOYGJwi/NSShTSZDA7U2VFSc=";
    "layer-17.safetensors" = "sha256-P4j05AIk1x3DQliMzePsJKQqGqS/X5LorXnaj42coZk=";
    "layer-18.safetensors" = "sha256-0TFwsBAR4yi3o9RGzfWWcgdP7/7k9flCZ2RprCBSRGU=";
    "layer-19.safetensors" = "sha256-m1EfYo/3N1Vm1Wxk6VPzOsVa3IbIEnGDiHvUY+Suv6k=";
    "layer-20.safetensors" = "sha256-+jnIyKO8FJonynormlLKOMkxAAEM4iUDn7/PBPd52O8=";
    "layer-21.safetensors" = "sha256-Lv2ophduSSGdtmbIbva54RTmyTRaLCixOGtgHRU9FVo=";
    "layer-22.safetensors" = "sha256-YkNSp2kSSX7+lNEJZUqZMtiSgtiH8bobGtw8TDL53WU=";
    "layer-23.safetensors" = "sha256-HXCTGkeAhLMSCmw4Vnfr5ZUoM8Tg6XLW1JL3vfLDP7I=";
    "layer-24.safetensors" = "sha256-NXC5msSXCW1chE2VMS1cYw3nYliq5lCV57yAkgmO47M=";
    "layer-25.safetensors" = "sha256-5FgVdh/O69MVmbA5LHndJr1ClaPal3IIiTtKv6vKEDs=";
    "layer-26.safetensors" = "sha256-psBE5D0d6SYphaAwN1V9gX/YYrDjvA3FdyGGag0u9d0=";
    "layer-27.safetensors" = "sha256-Kn8jAxGcrFFoPAQlyF/Vnsb8jPGJC4mQdVkUt1FSlks=";
    "layer-28.safetensors" = "sha256-pupo+ebXISVItRIRs1YNn++9Xl3COTLeiKy8QCSfwu8=";
    "layer-29.safetensors" = "sha256-pPPe08EiLZqacnZrLDUXd2gnmWaY1BipkKH8OjZKq28=";
    "layer-30.safetensors" = "sha256-t7Jlfs/dFtfjMpqv8t08NU9JRSLvXOmY0oB1ykB9b7U=";
    "layer-31.safetensors" = "sha256-xAX9wsuKpa7zZmhsRQTzzJWQZFnA6WkUZ9bmul4Fl4M=";
    "layer-32.safetensors" = "sha256-bnWl35iuS2iqT760xVcMWiCXvOEyLQ0gWTJbmc9ojIE=";
    "layer-33.safetensors" = "sha256-Zqnd0qhROw5u8UfTyy8kgbbr5AJCQON0h8PfQEl/4aA=";
    "layer-34.safetensors" = "sha256-R0Nf5il1d3JN/INcOEZrvEcv8In1S5HbGaNR34ZowX8=";
    "layer-35.safetensors" = "sha256-/awEdd4z2UQqZjJrVtQBKgvkavr48hN7uX7rhtILexY=";
    "layer-36.safetensors" = "sha256-dIrZDmxEiKCeOmKm8OUB7HrlMOeq/68lVmpj8vQVXgU=";
    "layer-37.safetensors" = "sha256-/bFn9+Z1ArfCANsuVpIMO4TmzdFUXidxmc/biMD4wZM=";
    "layer-38.safetensors" = "sha256-HjOQblevowdC16DeuwhqolxAB5S/USaUAagyXFLO6eo=";
    "layer-39.safetensors" = "sha256-5OAc/vGo0RGeGANlwRXw3nf6yx1DLUTo3+zrpTxxHUM=";
    "mtp-int4.safetensors" = "sha256-1FMdDluwaMm65BqtbGefg6mwF7I8NJtONQMOq4bCaHA=";
    "mtp.safetensors" = "sha256-p1KKBPnVoQ6SHlxZ+D+2SkzHfRwvMqCJGdTgRcLr4tc=";
    "ngram_int8.safetensors" = "sha256-w2NvPb3JwvrijcSMHNOFZbjITbKFwhonY1ptyTcXTKc=";
    "preprocessor_config.json" = "sha256-h/Ic9bwsVNOTKub5waenuuT6CPYip4uSJC/ykfGqrTs=";
    "processor_config.json" = "sha256-fZp4NP5vGxUQFC+ZAC1RzvFlR2GXaSVkLwiZe03Cdq8=";
        "token_rank.bin" = "sha256-Ou+OhZjhB9MjoImvpqzWHfw5IbctTb1CEDdR2FhICIU=";
    "tokenizer.json" = "sha256-rPuLXxrv5bZwXLM/S9guBSXvzWwmZY8moVOXaWmDJi4=";
    "tokenizer_config.json" = "sha256-kFykENeS5qw1DIswR/SepRq16aLoPwVCJqaM9FgRLRU=";
    "chat_template.jinja" = "sha256-M9j+HLxJszIK9K/lSwC5yxTb8mdF4ihPpgG79G65WOA=";
    "config.json" = "sha256-6BuVIznn5SDs35evbF0cv29jTV8nTXLOcrJKEErIpPQ=";
    "generation_config.json" = "sha256-/XrtpLHFwjyAOBqzKga95modqaAmajrnXv9zlcg6Cfw=";
    "model.safetensors.index.json" = "sha256-tGt7/t4ATtRRo/Ng3kY0R7PBjfeITlyP6esapH30K3A=";
  };

  dflash2 = {
    "config.json" = "sha256-YoElhNDLWhgkqBQdeZbNVGqX35Uv54Wo5uDAfpaggB8=";
    "model.safetensors" = "sha256-UN0mPs7k6OjsJsGnw9O5YwRQMFSDw1ytL0tgy3rT3J0=";
  };
}
