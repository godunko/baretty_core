
## Encoder conventions

Encoder subprograms has three common parameters, in addition to feature
specific parameters:
 * `Buffer`: array to output encoded data
 * `Last`: index of the last code unit of the encoded data
 * `Success`: `in out` parameter, on input it specify whether encoding should
   be attempted (when its value is `True`), or just ignored (value is
   `False`). On output it specify whether data has been encoded, and `Last`
   was moved to actual position. When `Success` is `False` on output, it means
   that there is no enoght buffer to encode request, value of `Last` is not
   changed in this case. So, caller can transmit accumulated data and retry
   encode operation.