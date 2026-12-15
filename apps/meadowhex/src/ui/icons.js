const paths={
 wild:'M12 1 22 7v10l-10 6-10-6V7ZM12 5l1.8 5L19 12l-5.2 1.8L12 19l-1.8-5.2L5 12l5.2-2Z',
 guide:'M6 7a6 5 0 0 1 12 0c0 5-6 4-6 9m0 4v.5',
 hint:'M9 17h6c0-4 4-4 4-9A7 7 0 0 0 5 8c0 5 4 5 4 9ZM9 20h6m-5 2h4M9 8l3 3 3-3m-3 3v5',
 settings:'M10 2h4l.7 2.5 2 .9 2.4-1.1 2.5 3-1.3 2.3.7 1.6 2 .8v3l-2.6.6-1 2 1 2-3 2-2.2-1.3-2 .6-.7 2H9.5L9 20l-2-.9-2.2 1-2.5-3 1.4-2-1-2-2-.5V9.4L3.4 9l1-2-1-2 3-2 2.1 1.6L10 4Z M16 12a4 4 0 1 0-8 0 4 4 0 0 0 8 0',
 daily:'M4 5h16q1 0 1 2v13H3V5ZM7 3v4m10-4v4M3 10h18M12 12v6m-3-3h6m-5-2 4 4m-4 0 4-4',
 atlas:'M22 12a10 10 0 1 1-20 0 10 10 0 1 1 20 0ZM7 17l3-7 7-3-3 7zM10 10l4 4',
 shop:'M4 3h16l3 7q-2 4-5 1-3 3-6 0-3 3-6 0-3 3-5-1ZM4 13v8h16v-8M9 21v-6h6v6M8 4l-2 6m10-6 2 6',
 back:'M20 12H4m7-7-7 7 7 7',
 undo:'M9 5l-6 6 6 6M4 11h11a5 5 0 1 1 0 10h-3',
 rotate:'M13 3a9 9 0 0 1 7 13m-4-2 4 3 3-4M11 21a9 9 0 0 1-7-13m4 2L4 7 1 11',
 tiles:'M3 8l9-5 9 5-9 5zM3 12l9 5 9-5M3 16l9 5 9-5',
 score:'M12 2l9 5v10l-9 5-9-5V7zM12 6l1.7 4 4.3.3-3.3 3 1 4.2-3.7-2.2-3.7 2.2 1-4.2-3.3-3 4.3-.3Z',
 share:'M12 15V2m-5 5 5-5 5 5M6 10H3v12h18V10h-3',
 redraw:'M2 6h4q3 0 6 6t6 6h4m-4-4 4 4-4 4M2 18h4q2 0 4-3m4-6 3-3h5m-4-4 4 4-4 4',
 close:'M5 5l14 14M19 5 5 19'
}
export const icon=k=>'<svg aria-hidden="true" viewBox="0 0 24 24" stroke-width="'+(k==='settings'?0:1.85)+'" fill="'+(['settings','score'].includes(k)?'currentColor':'none')+'" stroke="currentColor" fill-rule="evenodd" stroke-linecap="round" stroke-linejoin="round"><path d="'+paths[k]+'"/></svg>'
