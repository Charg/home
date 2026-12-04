{
  host,
  ...
}:
{
  programs.ssh = {
    enable = true;
    enableDefaultConfig = false;
    includes = [ "~/.ssh/config.d/*" ];
    settings = {

      "*" = {
        AddKeysToAgent = "yes";
        ControlMaster = "auto";
        ControlPath = "~/.ssh/sockets/%C";
        ControlPersist = "10m";
        ForwardAgent = false;
        IdentitiesOnly = true;
        ServerAliveCountMax = 3;
        ServerAliveInterval = 30;
      };

      "github.com" = {
        ControlMaster = "auto";
        ControlPath = "~/.ssh/sockets/%C";
        ControlPersist = "10m";
        HostName = "github.com";
        IdentitiesOnly = true;
        IdentityFile = "~/.ssh/github";
        User = "git";
      };

      "mpc00-unlock" = {
        HostName = "mpc00.lab.internal";
        Port = 2222;
        User = "root";
        UserKnownHostsFile = "~/.ssh/known_hosts.d/mpc00";
      };

      "mpc00" = {
        HostName = "mpc00.lab.internal";
        Port = 22;
        User = "nixos";
        UserKnownHostsFile = "~/.ssh/known_hosts.d/mpc00";
      };

      "mpc01-unlock" = {
        HostName = "mpc01.lab.internal";
        Port = 2222;
        User = "root";
        UserKnownHostsFile = "~/.ssh/known_hosts.d/mpc01";
      };

      "mpc01" = {
        HostName = "mpc01.lab.internal";
        Port = 22;
        User = "nixos";
        UserKnownHostsFile = "~/.ssh/known_hosts.d/mpc01";
      };

      "nuc01-unlock" = {
        HostName = "nuc01.lab.internal";
        Port = 2222;
        User = "root";
        UserKnownHostsFile = "~/.ssh/known_hosts.d/nuc01";
      };

    };
  };

  services.ssh-agent = {
    enable = true;
  };

  # ensure GUI apps and services know about the the ssh-agent socket
  systemd.user.sessionVariables = {
    SSH_AUTH_SOCK = "$XDG_RUNTIME_DIR/ssh-agent";
  };

  home.file.".ssh/config.d/.keep".text = "# Managed by Home Manager";
  home.file.".ssh/sockets/.keep".text = "# Managed by Home Manager";

  home.file.".ssh/known_hosts.d/mpc00".text = ''
    [mpc00.lab.internal]:2222 ssh-mldsa44-ed25519 AAAAE3NzaC1tbGRzYTQ0LWVkMjU1MTkAAAVAyPzQf+Tw7q/1Dt3UhzdXqEDQAWfnYThFrinYKGO9Ec0J1NphGzYi9QUICtldIb+PXsmGAAAG+iFtCS9nvDmBZJDD76UhdSrJqcmyE2eKMgShY/P480BqEpAmFGbO836IgLSSF26Ho4KR/M877r5dNk/eF61OuItsVh7bLf78d5UTbZe3bnj1qJ1jHT6f+0Lx91wXxULXenSPuFrHOAdXa4kmNgZGfj/XFhK8GkqqCUzl00KG6TfxgNcUSzf7R02mTDFBqbHc/HNsZgw71xBkkxVPbbI3xIGVRM1R7xK4uqHxllbYRfU6JgZvCiLHlUlHCk1FQszR/QXxuONZXroN+C7U231RGqoazKYUP9GGUl4qTSGTdt2lrFqy0PzF5Gxt+4EeX0NO0LSdIIyNeL15iZQb1lOpkfn5UQ/lJki9/mKvzkIsZz5G7iEu8s4ivDKCvjQryiEOiHxWLhZlvlRDH9Qxuut+WFAAd+YnqE21RC5NTnF966xKE2aDkfPkrxFzrzBVxWjueycBDInOQSFgscF5YWOGB6t6kD67E2gyO6ox8R9Sl0oVF6xjNr7VN5AxhmXD/pQN9Guc644dDklGG9ZESzEAswtLaCb0GWqus5XJO1Qm9JBuPE3/35ZxdaPPmbQreHIWrCDPcW53JZW7QPz9+36Dm9CXqiFpOLPXwlzw3GI0nxCfMHlFqA+8w8NCGhD1YOK8HDAjvMhK14R//PWrK2/EsWiW77IK05Bord5vN4aFT+1cGBXjbqpFNqB6qwR7bWOtTEOfktUKrCNhxZMifo2kbYNwCxaLuGKIAC1xdveNBsJSVur8DITZ8zt9/bk53gSZ8zGoWK/Rdxvp5eWmeK+/ZMkzuidi6nLu6ZwDGYN6rFuDHygpTENGqtNDR4IQfDmdozgeknuW9UC9RgPfSWFNESfVpg/W8VheLD6CZnExzpdQki630ikGBbKN7VgzxXQ43pRtBv86XRYVuI30vluBYAomhOEKvRbjhkJNX10RAnE58yaNIJawicnMPuv4hmPHHof3SAst7fG188XVolOTiF59F4D7xe3ZZLu7MpLnPVMQwyJfXjdtgnWHZ6Kkq+Oz73ESsUFVLpQZKCfsSxZxXFe5g5ykxXlvCoVeHP4k1+sHbmf0bgAGr24eSBhrpiQbOtr1U+o4eDX4L024Yv7IT/Dzbsylittf+No9WXG1/r/2Hm8ZieYmujAEV3szy5aBiIJvRVlaDr//nfei5Qezzz13eMctpujBDBFspesWZ/ubx8KqC0P0NtyYnJs6ugJRPGW+npUrys+G2+MU+w6J4fokPpQF17s/Xpvln/TAcahzD4pBjt0je71RtlqkLx4du4slAcb+LHas4a4ETDPz2cywCdyXthvXhK3arNZHgsX5qYoP4+J3qHdqHin1wx2/LKcu9s8p24I53W6Mu0T+bwST7dkp+9FWamOm0ic8qTgFclN0pwf3wnQnGQ5/jwNUoLjIoGGMwTm9+TuW0J30l9Mic84ky6XEGVcJClUKOOx9zqYiimiJvYvVQZj6i1BwuqwFJmZcGXm+qszssHEBmn48UkEX5ks4Ja9lSqHPCym72U3i71Th4w6/QwHE+wzlQdQ9KSXxvhQbKTj9ShRcwpk7IrdITfW+9Wzix3KB3o+SkmfR2quCv7nKJ9o73B7E+CmpXnCgtXG1LaDXYKQfQwNeSO79nLPRXLM1fhJcttdWPAjmG50C5DCUr4pE0jYX36yMI4LO+1Te5IZ7fJDmOwRS4IYPFGQtRx7L02w0XEI2JPQxmo/O4MiW
    mpc00.lab.internal ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIC7XXWkYl1IaGq3ZSVF0xiS5oranQAS/Yr77tH8Cx9w8
  '';

  home.file.".ssh/known_hosts.d/mpc01".text = ''
    [mpc01.lab.internal]:2222 ssh-mldsa44-ed25519 AAAAE3NzaC1tbGRzYTQ0LWVkMjU1MTkAAAVA7LAXtWTHOT6WntFcho6c6T+bVcB1QsvE8kncKzjQfPFYb++qeB/rZeVjihrpeCiASIhKYX6OeL1nAqI6H9kMRksaOUCC2ZfTLvezhSGKx8a3YseHf0QpqllyAMEXaNxIvScxI9RhBaL6X7wUXFdwj8aZ4niU/HetQ3huPAupICvmQ9152Gi8fIKx3n/0yRKiUNnN64Dmfe1MY+oqVSpLhLK7jtwlJ6LLqEvXsXLwLqG+7/JmRwNiQcFgqmgQqCEfKpYroa/lpwwB91BA1pBdllfDVEC3Xa+Pvj6uaMecvjOQ94nLLRTqG8ZutO7XSf/1SSk6ZouaCdTsD/KcZR/bDcu/97ZOYrC8p/xaUerKcv/QTVUsf3iT0VfsUceKUSc7r/mjpvYl2wQdVVHdtw89/iq4Z9gALPeof0hrNbdol0ROQt/P+ZI8ikvvLyWJ2mBpRUOjcr9IOR3yY/Y0dcq29s0EONJt2CgDmlJNy1BTgrMeHK7jAXMPMMgDmsYZzAHg7LeFepCcyUqM+Xb6CTWM+wzsh8iZhJH2lk+JiZupj75R3xwe4bs4wm6PTg7MHqZ9fC3vJAjimWydMKTu6/t49pxsf8Jr1rtY5Dq0f2JipNvyGeTc3jx0H52Fueu0vZ7dEkpevwYBKXbJjsTixSbVsU2PlL4MfK0j9UwJLf11XNa31xTkyUM4EogBbSBurQy5kZ+ruGc0p3JrfEUDvVuNrtGWJKN5Rl+cclh5vSFnSGCOkcBwwmM95zJMKFi1qRHXa9xO3IxlbohKN6gRcO8oQ8d39aQfnvMn3bk5kgmXUqo6AMRxqHb3JyAm9PEkKO56SLZ2TP0w4xBiJ9qiSlijySrwgboFgYTScmxCsFnEL4ORkR4rcMStjlXIn8QfAd2Xm2EoLayHnesQUWwx4pGTBrTtQdy9sbL5Fr2pvrDDgqxSweHXxbsCbDgOYB1BcQeCZZ+NNJQTwBS0iX3updQECpjud57Hump3T6Bwpeky299UC7ikB7+4+iGWrBes2+B76VXCHpvKqwbUF31ObK4MPJU1FhNiavtXY/ewN8KSVYnU+CPtIVeDLfGQi+fiH/eBnPHaEgLpEGAwnBGDZRIfN7SDHjPPqfgE9oZF7lNc6e1rQYFkr7rQmtzYV0bHz3otjOmDGZCS0xNsFGcFWhFV54ICzvHi2sARK1wRxW9d5Gr9ivAyEH4hSMSkF191fjGbn27legEhr+yTlQCLdm8efI66j87f+ws/jcslG515IS1LJkOKipOZLIVTnP/j77gMaLVCwksfZONfy57KmiLXcAHl9hwcs5t4CaXvUSQktWMgSPPT1WfIOt7PA1QOubbGaJS2PwqBWjffnSEYSMzXnQz1Ha8G+lhMejt/2N21oOxxeF6Dm35tzIBCWRBO5BRrnl4v1Qy2LGE3X9hBtVPk/cM5DBrJl5l6zMHM6CFg5Z7KdwOOYvmiNm56ECvuOCwsxPbR5+xlI7cN6cSSp+XBgM+3e5edAk3Do/NaJdnzBw3I5HuCYT7zVK2khTyfbDDoQE5eas8iYzWqOT1VM6IX67JZiiN8dS/sl8zn+dgLjcvE2pZ2qWEMQSveZmtxdtbMHPbTf9peFOSsSYsczC638gLaTTTOqnmsHHxb+z+YQFyYHMB+l34UEsBxK+i1rc9y3OercPEdyHy0JFkY3KNiKVl149vLJIkBTBy6RL9kUfx961i89J+KSl07SiB83kl6BXl6uyeh8Mwx45QtftZHSzS9q7gPdWMR2hKlyyDK+RtMv9KR/dIVbx6SW2DLENzS
    mpc01.lab.internal ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIPrBTt1ILjEDGteqTAtIAkQBHNYHfDOdnBWbPb2SXVi2
  '';

  home.file.".ssh/known_hosts.d/nuc01".text = ''
    [nuc01.lab.internal]:2222 ssh-mldsa44-ed25519 AAAAE3NzaC1tbGRzYTQ0LWVkMjU1MTkAAAVAilf4sf1IeHiYcfa945stGBY3L26sV40EF31A/ZfNUPwvivue8pcy5jYwldQc1Wa1lypqRgzW/P56KuKQT7zArSwzUfdeAq/OTrRmLtDwNTSsQVg6aNAG+jLgbprboo3m9pv7sFTnYTLmTW7HoQRuy87MztJelRi2w/ieZT3UPPBTXsAllexlK3YkVqcg+2s8Ti1oSHZ94wj17TOH/5RJqm/hWpYwZbPMnHOLZKhjwKdsxcN1zYFGKVp/jU0ZUGQyzjI8yC+kHEki5Qvmu+lgMFVcKrnaOKEbQEPmW7oUsY72itRkQQb8hZa5XWL40rLWsOIc+f6cafvPt4crD1MeXReZ80jEiDRQHp4rkYviWqtwVhB2LZcpvIj8IAEBmJv/TEyyYt+AUTmUCRYQ5CcfpgFmkUrd+eaSGh3bzoYKHLC/HkUIM8rAPuFFFsJjcb6Bmhhoe4g7LG0UN6jJTDopmu1IoUqv0MKfIbcFw+5YsFqjdlqhn29wyNmZGvcd2c0NXh6DYugPrEw3p88orvmRfRO2XMbXoySoR3+V3a0D24WmdBI2DFwILOnTquY0b+ksCm91YgG0zah5QU292i8KztzRrZJarTh/g6OEafS06H1/pMkA75eGWK7PnTo7i7eDyOEDfS6wkYXvXqvK8lcjMeRNhE1wLxJY6dYD21QXVG9mMQvFn5UYYIRD2DBK7Xcfsj0vwBkExb/L+ZlviWqp7SxtkOZOG1V60hM5moL6g46c4wLNr/wYzRDIOIdl03kTDvAC4IGbaWHl0wbb5P/wCKXd0CWCYyGxqzIeiUdWrmFXEExweV2nXkNuxXLEXeww5Bg5bIoa8toJw5CeWbMoCLHquQgDsJgQ1ME2pC6RtlYTb5/CRHmU1V2bpKqJEmsq4c653YQEeXS9TBndHqYeeFDS0RuTFZBy/l1/HVZtByWj0+d+nJXbf2NJb/Q0iBxeyt0dvbjwOhGyba4qZ73BDEFTzsOpZvHTk8QNsUOy1R+cUrp6/99TNjmpD/HVRGTmCmMVAscUOs+m2tQJkjpIDKGCEb6G2DHrHiI6T9oC6J391i1EEzSnafDnjhlPBXtbgCfQUUBxA5YuJSlirLXH/i4lm8UD3hRaX1omz2mh28QSVuchk6dfBEF/MhVOsi0bt4ouIUtLDoOP6iHrsiWuKh9G3/J6nNlvADHVYbbX3bXXbicdEeXFum7ybSPkYD8liTA6fAFXqpcUtzaZKlJ1eiEr49ZnZdZPxnT03i/nzAOinQUT1wXzfCxKhRanxHbupkvZleb4U6OCbQn4Ykhk9bR/s0+on6c4kGJTbDKeU/LBSfcgdXhy4NTSGvJ6ROKAea6KkqYhOfSCzJ/ld+4eYg4dxftvAK/+7HJZrTgNjad89JCOoKuyyGFKYK/InXFipskdKBy1FeEaoT7B75f7OuofuIJk/QFUHVsTSItqutsUKtdzynF/xxydT7AlOe2YrL8vWrH5DSOMdoZHO1cmirZaZav4zE/k9GQhkDpvt6OxZzTZwdMd+e89JFQ/4y0SWeDqtf/otyotRQ+lOpWNeAxqPYC/Si92EOPzpB/Xj3xQJJj3HZf/nMx+dPzTJGEMyePmke10BDnz872zB4j12fSmC3dDe+T+9m8pqEzKPj8+eCMeOFxINxQNRNdBAtQYjF0gJQx1nFJG09IvO/yGkBbPx69g+j1Q1WZbHyWnAe+3O+BQ4hX/jghDmsRSeTVGx5NoaNmcqpE/lF5U4jsOwTvk7XwPpRGe1W9wBt4Dp2WN2j6aw4qa4fCSLgcv2JnQ
  '';
}
