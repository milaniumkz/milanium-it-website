(function(m,e,t,r,i,k,a){
    m[i]=m[i]||function(){(m[i].a=m[i].a||[]).push(arguments)};
    m[i].l=1*new Date();
    for (var j=0;j<document.scripts.length;j++) {
        if (document.scripts[j].src===r) return;
    }
    k=e.createElement(t);a=e.getElementsByTagName(t)[0];
    k.async=1;k.src=r;a.parentNode.insertBefore(k,a);
})(window,document,'script','https://mc.yandex.ru/metrika/tag.js?id=114676253','ym');
ym(114676253,'init',{ssr:true,webvisor:true,clickmap:true,ecommerce:"dataLayer",referrer:document.referrer,url:location.href,accurateTrackBounce:true,trackLinks:true});

function trackContactClick(event) {
    if (event.type === 'auxclick' && event.button !== 1) return;
    const link = event.target.closest?.('a[href]');
    if (!link) return;

    const destination = new URL(link.href);
    const goalsByHost = {
        'wa.me': 'contact_whatsapp',
        't.me': 'contact_telegram',
        'www.instagram.com': 'contact_instagram',
        'max.ru': 'contact_max'
    };
    const goalsByProtocol = {
        'mailto:': 'contact_email',
        'tel:': 'contact_phone'
    };
    const goal = goalsByProtocol[destination.protocol] || goalsByHost[destination.hostname];
    if (typeof goal === 'string') window.ym(114676253, 'reachGoal', goal);
}

document.addEventListener('click', trackContactClick, true);
document.addEventListener('auxclick', trackContactClick, true);
