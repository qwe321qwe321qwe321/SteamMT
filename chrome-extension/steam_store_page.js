(
    function() {
        SteamMT.loadPreference(() => {
            if (!SteamMT.preference.storePageExtension) {
                console.log(SteamMT.preference)
                return
            }

            const otherSiteInfoElement = document.querySelector("div.apphub_OtherSiteInfo");
            const communityElement = otherSiteInfoElement.querySelector("a");
            // #queueCtn only exists when logged in; logged-out pages only have div.queue_ctn
            // (containing the "Sign in to add this item to your wishlist" notice).
            const queueCtnElement = document.getElementById("queueCtn")
                || document.querySelector("div.queue_ctn")
                || document.getElementById("queueActionsCtn");
            // insert to top one child.
            const queueSmallButtonDivElement = document.createElement("div");
            queueSmallButtonDivElement.style.paddingLeft = "16px";
            queueSmallButtonDivElement.style.paddingRight = "16px";

            if (queueCtnElement) {
                queueCtnElement.insertBefore(queueSmallButtonDivElement, queueCtnElement.firstChild);
            }
            function createNewLargeButton(text, url) {
                const newElement = communityElement.cloneNode(true);
                newElement.classList.add("ex-site-button");
                newElement.href = url;
                newElement.querySelector("span").innerText = text;
                otherSiteInfoElement.insertBefore(newElement, communityElement);
            }
    
            function createNewTinyButton(text, url) {
                const btn = document.createElement("a");
                btn.href = url;
                btn.classList.add("app_tag");
                btn.style = "display: inline-block";
                btn.innerText = text;
                queueSmallButtonDivElement.appendChild(btn);
            }
    
            function getAppId() {
                return document.location.href.match(".*/app/([0-9]+).*")[1];
            }
    
            function replaceArgumentedLink(url) {
                return url.replace('${appId}', getAppId())
            }
    
            function getMicroTrailerLink() {
                // New store page (2025+): trailers are listed in the carousel's data-props,
                // and the micro trailer sits next to the video manifests.
                const manifestLink = getFirstTrailerManifestLink();
                if (manifestLink) {
                    return manifestLink.replace(/[^\/]*$/, "microtrailer.webm");
                }
                // Legacy store page: derive from the movie thumbnail.
                const firstVideoLink = getFirstVideoLink();
                if (firstVideoLink) {
                    return firstVideoLink.replace(/(.*\/steam\/apps)\/([0-9]+)\/(.*)/, "$1/$2/microtrailer.webm");
                }
            }

            function getFirstTrailerManifestLink() {
                const el = document.querySelector("[data-featuretarget='gamehighlight-desktopcarousel'][data-props]");
                if (!el) {
                    return null;
                }
                try {
                    const trailer = JSON.parse(el.dataset.props).trailers?.[0];
                    const manifest = trailer?.hlsManifest || trailer?.dashManifests?.[0];
                    return manifest ? manifest.split("?")[0] : null;
                } catch {
                    return null;
                }
            }

            function getFirstVideoLink() {
                const el = document.querySelector(".highlight_strip_item.highlight_strip_movie > img.movie_thumb");
                return el ? el.src : null;
            }


            try {
                SteamMT.preference.largeButtons.forEach(
                    linkButton => createNewLargeButton(linkButton.name, replaceArgumentedLink(linkButton.url)));
            } catch {

            }

            try {
                SteamMT.preference.tinyButtons.forEach(
                    linkButton => createNewTinyButton(linkButton.name, replaceArgumentedLink(linkButton.url)));
            } catch {
                
            }
            // Micro trailer is always the last button.
            const microTrailer = getMicroTrailerLink();
            if (microTrailer) {
                createNewTinyButton("Micro Trailer", microTrailer);
            }
        })
    }
)()