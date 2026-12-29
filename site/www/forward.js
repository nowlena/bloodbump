export default {
  fetch(request) {
    const { pathname, search } = new URL(request.url);
    return Response.redirect(`https://bloodbump.com${pathname}${search}`, 301);
  },
};
